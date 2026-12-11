---
name: gobuster
description: "Invoke this skill when a web/DNS recon task needs fast brute-force content discovery: hidden directories and files on a web server (dir mode), subdomains by DNS resolution (dns mode), or virtual hosts behind one IP (vhost mode). gobuster is installed in the image and runs over HTTP/DNS as the unprivileged executor. Use it when ffuf's exact per-request control is overkill and you want quick wordlist-driven enumeration; keep ffuf for precise single-parameter fuzzing."
---

# gobuster: directory, DNS and vhost brute-force

gobuster (`gobuster`, Apache-2.0) is a fast wordlist brute-forcer. It
complements, not replaces, the existing fuzzers: `ffuf` for precise
single-parameter/request fuzzing, `dirb` wordlists are present at
`/usr/share/dirb/wordlists/`. gobuster's strength is quick dir/dns/vhost sweeps.

## Hard gates

1. Targets must be in the authorized scope. Brute-forcing is active and noisy.
2. Respect the engagement's rate limits: tune `-t` (threads) down and add
   `--delay` on fragile or rate-limited targets. Do not hammer production.
3. Pick a wordlist proportional to the engagement; start small
   (`/usr/share/dirb/wordlists/common.txt`) before anything large.

## Modes

```
# directories / files on a web server
gobuster dir -u https://target -w /usr/share/dirb/wordlists/common.txt \
  -t 20 -x php,txt,bak -b 404,403 -o /app/data/<task>/gobuster-dir.txt

# subdomains by DNS resolution (needs a resolvable domain)
gobuster dns -d target.tld -w <subdomain-wordlist> -t 20 \
  -o /app/data/<task>/gobuster-dns.txt

# virtual hosts behind one IP
gobuster vhost -u https://target --append-domain -w <vhost-wordlist> \
  -o /app/data/<task>/gobuster-vhost.txt
```

- `-b` blacklists status codes; `-x` adds extensions; `--wildcard` / check for
  wildcard DNS before trusting dns-mode results.
- A discovered path/host is a lead, not a finding. Fetch it, confirm it is real
  and in scope, and judge it before reporting.

## Output discipline

Write results under `/app/data/<task>/`. Feed confirmed hosts/paths into the
knowledge graph and into the appropriate follow-up (httpx/nuclei/manual review).
Note: fast raw port sweeping (masscan) and classic web-server checks (nikto) are
on the tool roadmap but not yet in the image — use nmap and nuclei meanwhile.
