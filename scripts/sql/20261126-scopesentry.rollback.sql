-- Undo scripts/sql/20261126-scopesentry.sql.
-- The row itself is kept: ARTEX ships a placeholder "ScopeSentry" data source
-- (db/db.go) and the asset-sync pages expect the name to exist, so the rollback
-- restores the shipped state (no URL, no key, disabled) instead of deleting.

\set ON_ERROR_STOP on

DELETE FROM agent_visibility
WHERE resource_kind = 'mcp'
  AND resource_id IN (SELECT id FROM mcp_servers WHERE name = 'ScopeSentry');

UPDATE mcp_servers
SET url = '', env = '{}'::jsonb, enabled = false,
    last_connect_at = NULL, last_connect_ok = NULL, last_connect_err = NULL,
    updated_at = now()
WHERE name = 'ScopeSentry';

SELECT id, name, url, enabled, last_connect_ok
FROM mcp_servers WHERE name = 'ScopeSentry';
