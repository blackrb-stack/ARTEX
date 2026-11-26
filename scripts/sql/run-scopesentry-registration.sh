#!/bin/sh
# Runs scripts/sql/20261126-scopesentry.sql with the MCP API key read from
# services/scopesentry/.env, so the key never lands on a command line or in git.
#
#   docker cp services/scopesentry/.env artex-postgres-1:/tmp/ss.env
#   docker cp scripts/sql/20261126-scopesentry.sql artex-postgres-1:/tmp/ss.sql
#   docker cp scripts/sql/run-scopesentry-registration.sh artex-postgres-1:/tmp/run.sh
#   docker exec artex-postgres-1 sh /tmp/run.sh
set -eu
key=$(sed -n 's/^SS_API_KEY=//p' /tmp/ss.env | tr -d '\r')
psql -X -v ON_ERROR_STOP=1 -v "key=$key" -U artex -d artex -f /tmp/ss.sql
rm -f /tmp/ss.env /tmp/ss.sql /tmp/run.sh
