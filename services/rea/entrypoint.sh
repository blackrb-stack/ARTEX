#!/bin/bash
# Serve rea's MCP catalog over Streamable HTTP at /mcp.
# rea binds loopback only unless allowed hosts are declared; ARTEX dials this
# container by compose service name, so the Host header is `rea` (port
# stripped during normalization) and must be in the allowed list.
set -uo pipefail

MCP_PORT="${REA_MCP_PORT:-9002}"
ALLOWED_HOSTS="${REA_ALLOWED_HOSTS:-rea,localhost,127.0.0.1}"

echo "[rea-entrypoint] rea mcp http on 0.0.0.0:${MCP_PORT}/mcp (allowed hosts: ${ALLOWED_HOSTS})"
exec rea mcp --http --host 0.0.0.0 --port "$MCP_PORT" --allowed-hosts "$ALLOWED_HOSTS"
