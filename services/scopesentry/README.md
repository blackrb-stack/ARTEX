# ScopeSentry (ASM / recon platform) as ARTEX's asset data source

Upstream: <https://github.com/Autumn-27/ScopeSentry>. ARTEX talks to it over MCP
and also pulls its assets into its own company/asset model
(`server/sync_scopesentry.go`, `GET|POST /api/sync/scopesentry/*`).

This stack runs **beside** the ARTEX stack, in its own compose project, and joins
the ARTEX network so ARTEX can reach it by service name.

## Files

| file | role |
| --- | --- |
| `compose.yml` | mongodb + redis + `scope-sentry` (web/MCP) + `scopesentry-scan` (scan node) |
| `.env` | generated Mongo/Redis credentials + the ScopeSentry MCP API key (`SS_API_KEY`); git-ignored |

Two deliberate deviations from upstream `single-host-deployment.yml`, both explained
in `compose.yml` comments:

1. no `network_mode: host` (broken/partial on Docker Desktop) — the scan node joins
   `scopesentry-network` and reaches Mongo/Redis by service name, with `NET_RAW` +
   `NET_ADMIN` so SYN/raw probes still work;
2. Mongo/Redis are not published on the host and the web/MCP port is published on
   `127.0.0.1:8082` only; `scope-sentry` additionally joins the external
   `artex_default` network. Volumes are named volumes, not bind mounts (a live
   MongoDB data directory under OneDrive risks corruption).

## Bring it up

```powershell
# artex_default must exist first
docker compose -f C:\Users\black\ARTEX\docker-compose.yml up -d

docker compose -f C:\Users\black\ARTEX\services\scopesentry\compose.yml `
  --env-file C:\Users\black\ARTEX\services\scopesentry\.env up -d
```

Web UI / MCP endpoint: <http://127.0.0.1:8082> (`/mcp`).
Initial login is user `ScopeSentry`; the generated password is in the container:

```powershell
docker exec scope-sentry cat /opt/ScopeSentry/PASSWORD
```

## Register the data source in ARTEX

The API key is created once (web UI → API Key page, or `POST /api/apikey/create`)
and kept in `services/scopesentry/.env` as `SS_API_KEY=ssk_...`. Then:

```powershell
docker cp services\scopesentry\.env artex-postgres-1:/tmp/ss.env
docker cp scripts\sql\20261126-scopesentry.sql artex-postgres-1:/tmp/ss.sql
docker cp scripts\sql\run-scopesentry-registration.sh artex-postgres-1:/tmp/run.sh
docker exec artex-postgres-1 sh /tmp/run.sh   # reads the key, runs the SQL, cleans up
```

That writes the `ScopeSentry` row in `mcp_servers` (`transport=http`,
`url=http://scope-sentry:8082/mcp`, `env={"X-API-Key": "ssk_..."}` — `env` doubles as
the HTTP header map) and grants it to `worker`, `auto`, `pentest`. The name is
load-bearing: `server/sync_scopesentry.go` looks the row up as `ScopeSentry`.

`mcp_servers.env` is an encrypted-at-rest column; the plaintext write is transient and
the app re-seals it at startup (`db/secrets.go` backfill), so either psql or the ARTEX
UI can be used.

Roll back with `scripts/sql/20261126-scopesentry.rollback.sql` (restores the shipped
placeholder state rather than deleting the row, because ARTEX seeds that name).

Verify after an ARTEX restart — discovery must log and cache:

```powershell
docker logs artex-artex-1 2>&1 | Select-String '\[mcp\].*ScopeSentry'
docker exec artex-postgres-1 psql -U artex -d artex -tAc "SELECT count(*) FROM mcp_tools_cache WHERE server_id=1;"
```

Expected: `ScopeSentry discovered 17 tools and cached them`, `last_connect_ok = t`.
The tools are skill-gated (`skills/scopesentry/SKILL.md` declares `mcps:
ScopeSentry`), so they stay locked until the agent loads the skill — same mechanism as
`msf` / `rea`.

## What is pre-staged (no traffic has been sent to any target)

Project `nanumsecure.co.kr` (tag `artex`) plus three scan templates. Templates do not
run by themselves and **no scan task exists yet** — the recon is started only when the
attack task is started:

| template | modules |
| --- | --- |
| `artex-stage1-subdomain` | SubdomainScan(subfinder), SubdomainSecurity(SubdomainTakeover) |
| `artex-stage2-assetmap` | PortScanPreparation, PortScan, PortFingerprint, AssetMapping, AssetHandle, URLScan(wayback, katana), WebCrawler, URLSecurity, DirScan |
| `artex-vuln-nuclei` | VulnerabilityScan(nuclei) |

Run it as two stages (upstream guidance: distributed tasks dispatch per single target,
so one root domain doing the whole pipeline on one node gets slow and uneven):
stage 1 `targetSource=general` + `artex-stage1-subdomain`, wait with `get_task`, then
stage 2 `targetSource=subdomain` + `search=task=="<stage-1 name>"` +
`artex-stage2-assetmap`, `bindProject` set to the project ObjectID.

## Gotchas found on this box

- `.env` must be LF-terminated: a CRLF `SS_API_KEY` line puts a trailing `\r` into the
  `X-API-Key` header and the MCP dial fails with
  `net/http: invalid header field value for "X-Api-Key"`.
- `create_project` through MCP creates the project only; scan tasks are a separate
  call, which is what makes the pre-staging above safe.
