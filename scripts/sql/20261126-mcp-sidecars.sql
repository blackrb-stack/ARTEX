-- Register the msf + rea MCP sidecars and bind them to the attack agents.
-- One-time setup for the compose services defined in services/msf and
-- services/rea; idempotent (re-running is a no-op).
--
-- The msfmcpd bearer token is passed in, never stored in this file:
--   psql -X -v ON_ERROR_STOP=1 -v tok="$MSF_MCP_TOKEN" \
--     -d artex -f scripts/sql/20261126-mcp-sidecars.sql
--
-- Requires the msf/rea containers to be up so the server can reach
-- http://msf:9001/mcp and http://rea:9002/mcp on the compose network.

\set ON_ERROR_STOP on
\if :{?tok}
\else
\warn 'missing -v tok="$MSF_MCP_TOKEN" (see .env: MSF_MCP_TOKEN)'
\quit
\endif

-- 1. MCP servers ------------------------------------------------------------
DELETE FROM mcp_servers WHERE name IN ('msf', 'rea');
INSERT INTO mcp_servers (name, transport, url, env, enabled, timeout_seconds) VALUES
  ('msf', 'http', 'http://msf:9001/mcp',
   jsonb_build_object('Authorization', 'Bearer ' || :'tok'), true, 120),
  ('rea', 'http', 'http://rea:9002/mcp',
   '{}'::jsonb, true, 300);

-- 2. Bind the sidecars to the attack executors (worker, auto, pentest).
-- Skill-gated MCP servers need BOTH the server and the matching skill visible
-- to the agent; msf/rea tools stay locked until the skill is loaded.
INSERT INTO agent_visibility (agent_id, resource_kind, resource_id, enabled)
SELECT a.id, 'mcp', m.id, true
FROM agents a CROSS JOIN mcp_servers m
WHERE a.key IN ('worker', 'auto', 'pentest') AND m.name IN ('msf', 'rea')
ON CONFLICT DO NOTHING;

-- 3. Unify skill visibility: worker, auto and pentest share the identical,
-- full skill set from skills/ (as mounted at /app/skills in the container).
INSERT INTO agent_skill_visibility (agent_id, skill_name, enabled)
SELECT a.id, s.skill_name, true
FROM agents a
CROSS JOIN (VALUES
  ('api-recon'), ('api-security'), ('bbot-recon'), ('codeaudit'),
  ('edr-bypass-re'), ('msf'), ('patch-diff'), ('php2shell'),
  ('playwright-cli'), ('rea'), ('scopesentry'), ('third-party-code-review')
) AS s(skill_name)
WHERE a.key IN ('worker', 'auto', 'pentest')
ON CONFLICT DO NOTHING;

-- Verify ---------------------------------------------------------------------
SELECT a.key, v.resource_kind, s.name AS mcp_name
FROM agent_visibility v
JOIN agents a ON a.id = v.agent_id
JOIN mcp_servers s ON v.resource_kind = 'mcp' AND s.id = v.resource_id
ORDER BY a.id, s.name;

SELECT a.key,
       count(sk.skill_name) AS skills,
       string_agg(sk.skill_name, ', ' ORDER BY sk.skill_name) AS list
FROM agents a
LEFT JOIN agent_skill_visibility sk ON sk.agent_id = a.id AND sk.enabled
GROUP BY a.key, a.id
ORDER BY a.id;
