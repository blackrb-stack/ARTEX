#!/bin/bash
# msf sidecar bring-up: local postgres -> framework database.yml -> msfrpcd
# (127.0.0.1 only) -> msfmcpd HTTP MCP on :9001 with dangerous tools enabled.
# Kali's own msfdb is systemctl-based and cannot run in a container, so the
# database steps it performs (role, db, config/database.yml) are done here.
set -uo pipefail

MSF_DIR=/usr/share/metasploit-framework
cd "$MSF_DIR"

: "${MSF_RPC_USER:?MSF_RPC_USER must be set}"
: "${MSF_RPC_PASS:?MSF_RPC_PASS must be set}"
MSF_RPC_PORT="${MSF_RPC_PORT:-55553}"
MCP_PORT="${MSF_MCP_PORT:-9001}"
MSF_DB_PASS="${MSF_LOCAL_DB_PASS:-artexmsf}"

# --- local postgresql (this sidecar's own; ARTEX's postgres is separate) ------
PGVER="$(ls /usr/lib/postgresql 2>/dev/null | sort -n | tail -1)"
if [ -z "$PGVER" ]; then
  echo "[msf-entrypoint] FATAL: no postgresql cluster directory found" >&2
  exit 1
fi
pg_ctlcluster "$PGVER" main start 2>/dev/null || true
for i in $(seq 1 30); do
  pg_isready -q && break
  sleep 1
done
if ! pg_isready -q; then
  echo "[msf-entrypoint] FATAL: postgres did not come up" >&2
  exit 1
fi

if ! su - postgres -c "psql -tAc \"SELECT 1 FROM pg_user WHERE usename='msf'\"" | grep -q 1; then
  su - postgres -c "psql -q -c \"CREATE USER msf WITH PASSWORD '${MSF_DB_PASS}'\""
fi
if ! su - postgres -c "psql -tAc \"SELECT 1 FROM pg_database WHERE datname='msf'\"" | grep -q 1; then
  su - postgres -c "createdb -O msf msf"
fi

cat > config/database.yml <<EOF
production:
  adapter: postgresql
  database: msf
  username: msf
  password: ${MSF_DB_PASS}
  host: 127.0.0.1
  port: 5432
  pool: 5
EOF
echo "[msf-entrypoint] database configured (msf@127.0.0.1:5432/msf)"

# --- msfrpcd -f: MessagePack RPC in the FOREGROUND, loopback only ------------
# msfrpcd daemonizes by default (the parent exits right away, which breaks the
# liveness check and crash-loops the container); -f keeps it attached. Do NOT
# use `msfrpc` instead: that binary is an IRB client shell, not a server. The
# framework database schema auto-migrates on first boot (slow; hence the long
# wait).
./msfrpcd -f -U "$MSF_RPC_USER" -P "$MSF_RPC_PASS" -p "$MSF_RPC_PORT" -a 127.0.0.1 \
  >> /var/log/msfrpcd.log 2>&1 &
RPC_PID=$!
echo "[msf-entrypoint] msfrpcd -f starting (pid $RPC_PID, first boot migrates the DB)"
for i in $(seq 1 300); do
  if ! kill -0 "$RPC_PID" 2>/dev/null; then
    echo "[msf-entrypoint] FATAL: msfrpcd exited:" >&2
    tail -n 40 /var/log/msfrpcd.log >&2
    exit 1
  fi
  if curl -sk -m 2 "https://127.0.0.1:${MSF_RPC_PORT}/api/" >/dev/null 2>&1; then
    echo "[msf-entrypoint] msfrpcd is up on 127.0.0.1:${MSF_RPC_PORT}"
    break
  fi
  if [ "$i" -eq 300 ]; then
    echo "[msf-entrypoint] FATAL: msfrpcd did not start listening in 300s:" >&2
    tail -n 40 /var/log/msfrpcd.log >&2
    exit 1
  fi
  sleep 1
done

# --- msfmcpd: MCP over Streamable HTTP for ARTEX ------------------------------
# Dangerous actions are ON: this is an authorized-target demo and the gated
# tools (module run/check, session write/stop) are the point of the sidecar.
# MSF_MCP_AUTH_TOKEN is required so ARTEX can present a stable bearer token.
: "${MSF_MCP_TOKEN:?MSF_MCP_TOKEN must be set}"
export MSF_MCP_TRANSPORT=http
export MSF_MCP_HOST=0.0.0.0
export MSF_MCP_PORT="$MCP_PORT"
export MSF_MCP_AUTH_TOKEN="$MSF_MCP_TOKEN"
export MSF_MCP_DANGEROUS_ACTIONS=true
export MSF_API_TYPE=messagepack
export MSF_API_HOST=127.0.0.1
export MSF_API_PORT="$MSF_RPC_PORT"
export MSF_API_SSL=true
export MSF_API_USER="$MSF_RPC_USER"
export MSF_API_PASSWORD="$MSF_RPC_PASS"
export MSF_AUTO_START_RPC=false

echo "[msf-entrypoint] msfmcpd listening on 0.0.0.0:${MCP_PORT}/mcp (dangerous actions: enabled)"
exec ./msfmcpd --enable-dangerous-actions
