-- Rollback for 20261126-mcp-sidecars.sql: removes the msf/rea servers, their
-- agent bindings, and the unified skill rows for worker/auto/pentest.
-- Note: this leaves those three agents with no skill rows at all, which is
-- looser than the state before the forward migration (worker had a few
-- per-agent skill rows set through the UI). Re-add those through the UI if
-- needed.
DELETE FROM agent_skill_visibility
WHERE agent_id IN (SELECT id FROM agents WHERE key IN ('worker', 'auto', 'pentest'));

DELETE FROM agent_visibility
WHERE resource_kind = 'mcp'
  AND resource_id IN (SELECT id FROM mcp_servers WHERE name IN ('msf', 'rea'));

DELETE FROM mcp_servers WHERE name IN ('msf', 'rea');
