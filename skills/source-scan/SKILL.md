---
name: source-scan
description: "Invoke this skill for white-box source and supply-chain review of code the operator provided or fetched (a repo, an application, an uploaded archive, a container image, or IaC): SAST with semgrep, hardcoded-secret detection with gitleaks, and dependency / IaC / container / filesystem vulnerability scanning with trivy. Use it to find and triage issues fast across a codebase, then confirm the real ones with codeaudit's manual tracing before reporting."
---

# source-scan: SAST, secrets and supply-chain (semgrep, gitleaks, trivy)

Three scanners, all installed in the image and all file/HTTPS-only (no raw
sockets, no root), so they run as the unprivileged executor against source the
operator authorized you to read. They are the breadth-first pass; `codeaudit` is
the depth pass that proves a finding before it goes in a report.

- `semgrep` (LGPL-2.1, own venv `/opt/semgrep`) — pattern/dataflow SAST.
- `gitleaks` (MIT) — hardcoded secrets in files and git history.
- `trivy`  (Apache-2.0) — dependency (SCA), container image, filesystem and IaC
  vulnerabilities, plus its own secret and misconfig scanners.

## Scope rules

1. Scan only code/artifacts inside the task's authorized scope. Treat an
   uploaded archive as untrusted data: unpack it into its own empty directory
   and pass that path as an argument; never run it.
2. Production/first-party code is the target. Vendored, generated and test code
   are noise — note the dependency boundary, do not report findings inside them
   (trivy SCA is the exception: it exists to flag vulnerable dependencies).
3. These tools produce **candidates**, not findings. Every reported issue must
   pass the standing finding-quality and adversarial gates: read the sink
   source, confirm reachability, and show impact. Hand confirmed candidates to
   `codeaudit` for forward tracing when the flow is non-trivial.

## semgrep (SAST)

```
semgrep scan --config auto --json-output=/app/data/<task>/semgrep.json <dir>
# offline/air-gapped: ship a rules pack and point at it instead of --config auto
semgrep scan --config /app/data/rules/ --sarif-output=... <dir>
```
- `--config auto` downloads the community ruleset over HTTPS. In an offline or
  egress-allowlisted deployment that fetch fails: bake a rules directory and use
  `--config <dir>`. Record which ruleset was used in the finding.
- Triage by `rule_id` + file:line. Re-read the sink before trusting a hit;
  semgrep's taint rules have false positives on sanitized paths.
- `--severity ERROR` first, then WARNING. Do not report INFO-level style hits.

## gitleaks (secrets)

```
gitleaks detect  --source <repo> --report-format json --report-path /app/data/<task>/gitleaks.json   # scans git history
gitleaks dir     --source <dir>  --report-format json --report-path ...                               # no .git / loose files
```
- A hit is a candidate: confirm the secret is live/real (format, entropy, and
  whether it is a placeholder or test fixture) before reporting. A rotated or
  example key is not a finding; say so.
- History scan matters: a secret removed from HEAD but present in an old commit
  is still disclosed. Cite the commit.

## trivy (SCA / image / fs / IaC / config)

```
trivy fs      --scanners vuln,secret,misconfig --format json -o /app/data/<task>/trivy-fs.json   <dir>
trivy image   --format json -o ...  <image:tag>        # a container image in scope
trivy config  --format json -o ...  <iac-dir>          # Terraform/K8s/Dockerfile misconfig
trivy repo    --format json -o ...  <git-url-or-dir>
```
- Trivy's vuln DB is fetched over HTTPS on first run. Offline: pre-download the
  DB (`trivy image --download-db-only`) into the image/data and run with
  `--skip-db-update --offline-scan`. Note DB staleness in the report.
- Cross-reference each reported CVE with the project's CVE/EPSS/KEV enrichment
  (see the CVE-intel pipeline) rather than reporting raw CVSS alone.
- Prioritise: fixed-version-available + reachable + KEV/high-EPSS first.

## Output discipline

Write raw JSON reports under `/app/data/<task>/` so the reporter and the
operator can inspect them. In findings, cite tool + rule/CVE id + file:line (or
image layer) as the evidence, and state what you did to confirm it beyond the
raw hit.
