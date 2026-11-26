---
name: msf
description: "Drive Metasploit Framework for exploit development, module execution, post-exploitation and loot handling through the msf MCP server running as a sidecar. Invoke when a task needs an exploit or auxiliary module run against an in-scope target, credential/loot bookkeeping, or session control after a foothold."
mcps: msf
---

# msf: Metasploit Framework sidecar

The msf MCP server (upstream `msfmcpd`) runs as a compose sidecar with its own
framework database. Its tools are named `mcp__msf__<tool>`. After this skill
loads, their names appear as deferred tools: fetch each tool's schema with
SearchExtraTools (for example `select:mcp__msf__msf_search_modules`, or keywords
like `msf module execute`), then invoke it with ExecuteExtraTool. There are only
16 tools; discover them once, do not re-enumerate per turn.

## 1. Canonical workflow

1. `msf_search_modules` with a keyword/type filter to find candidate modules;
   `msf_module_info` to read options, references and reliability before running
   anything.
2. `msf_module_check` for a no-fire dry check of a target (where the module
   supports it).
3. `msf_module_execute` with the module path and an options map (RHOSTS, LHOST,
   payload options, ...). Execution is asynchronous: it returns a job/task id.
4. Poll with `msf_module_results` / `msf_running_stats` until the job settles;
   read output there. Do not re-execute a module while its job is still running.
5. `msf_session_list` after a successful exploit; drive shells with
   `msf_session_read` / `msf_session_write` (one command at a time, read the
   output before the next). `msf_session_stop` when finished.

## 2. Bookkeeping tools (use them, cite them)

- `msf_host_info`, `msf_service_info`, `msf_vulnerability_info`: the framework
  DB's view of the target; useful cross-checks against your own recon.
- `msf_credential_info`, `msf_note_info`: credentials and notes the framework
  captured. Record anything task-relevant as facts in the knowledge graph and
  cite the msf evidence in findings.
- `msf_loot_info`: collected loot (creds, hashes, files). Loot stays in the msf
  sidecar DB; pull what you need via the loot tools instead of re-collecting.

## 3. Rules

- This deployment runs msf with dangerous actions ENABLED: `msf_module_execute`
  and session control really fire modules. Run modules ONLY against the
  authorized in-scope target from the task brief; never scan or exploit anything
  else, and prefer check/auxiliary modules over destructive exploits when a
  check answers the question.
- Keep noise consistent with the task's posture: one module at a time, no
  blanket port sweeps (nmap/httpx skills cover recon; msf is for exploitation
  and post-exploitation).
- A module that fails once: read `msf_module_results` output, adjust options
  once, then move on; do not brute-force module variants.
- The msf sidecar's database is separate from ARTEX's; treat its hosts/vulns as
  msf's view, and merge into your facts with the msf evidence id.
