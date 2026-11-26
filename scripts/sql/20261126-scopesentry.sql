-- Register the ScopeSentry asset-mapping data source (services/scopesentry/compose.yml)
-- in ARTEX as the "ScopeSentry" MCP server and make it usable by the attack agents.
-- One-time setup; idempotent (re-running is a no-op apart from refreshing the key).
--
-- The MCP API key is passed in, never stored in this file:
--   psql -X -v ON_ERROR_STOP=1 -v key="$SS_API_KEY" \
--     -d artex -f scripts/sql/20261126-scopesentry.sql
--
-- The scope-sentry container must be up and attached to the compose network, so
-- ARTEX can reach http://scope-sentry:8082/mcp by service name.
--
-- env is a secret column: this plaintext write is transient, the app re-encrypts it
-- at startup (see the backfill in db/secrets.go), and openSecret() reads either form.

\set ON_ERROR_STOP on
\if :{?key}
\else
\warn 'missing -v key="$SS_API_KEY" (see services/scopesentry/.env)'
\quit
\endif

-- 1. The data-source row. The name is load-bearing: server/sync_scopesentry.go
--    looks the row up as scopeSentryMCPName = "ScopeSentry", and the env map
--    doubles as the HTTP headers of the MCP request (X-API-Key).
INSERT INTO mcp_servers (name, transport, url, env, enabled, timeout_seconds)
VALUES ('ScopeSentry', 'http', 'http://scope-sentry:8082/mcp',
        jsonb_build_object('X-API-Key', :'key'), true, 120)
ON CONFLICT (name) DO UPDATE SET
  transport       = EXCLUDED.transport,
  url             = EXCLUDED.url,
  env             = EXCLUDED.env,
  enabled         = true,
  timeout_seconds = EXCLUDED.timeout_seconds,
  updated_at      = now();

-- 2. Make the server visible to the attack executors. skills/scopesentry/SKILL.md
--    declares `mcps: ScopeSentry`, so the tools are skill-gated: they are deferred
--    and locked until the agent loads the skill, exactly like msf/rea. Visibility
--    alone (without the skill) would put all 17 tools in the global prompt block.
INSERT INTO agent_visibility (agent_id, resource_kind, resource_id, enabled)
SELECT a.id, 'mcp', m.id, true
FROM agents a CROSS JOIN mcp_servers m
WHERE a.key IN ('worker', 'auto', 'pentest') AND m.name = 'ScopeSentry'
ON CONFLICT DO NOTHING;

-- Verify ---------------------------------------------------------------------
SELECT id, name, transport, url, enabled, timeout_seconds,
       (env ->> '__artex_enc' IS NOT NULL) AS env_sealed
FROM mcp_servers WHERE name = 'ScopeSentry';

SELECT a.key, m.name
FROM agent_visibility v
JOIN agents a ON a.id = v.agent_id
JOIN mcp_servers m ON v.resource_kind = 'mcp' AND m.id = v.resource_id
WHERE m.name = 'ScopeSentry'
ORDER BY a.id;
