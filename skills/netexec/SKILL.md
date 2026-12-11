---
name: netexec
description: "Invoke this skill when an authorized internal-network or Active Directory engagement needs protocol-level enumeration, credential validation/spraying, or post-auth actions over SMB, LDAP, WinRM, MSSQL, SSH, FTP, RDP, VNC or WMI. NetExec (the maintained CrackMapExec successor) is installed in the image and runs over ordinary TCP, so use it for host/share/user enumeration, null/guest checks, authenticated loot, and lateral-movement reconnaissance on in-scope internal hosts."
---

# netexec: internal-network and Active Directory operations

NetExec (`nxc`, BSD-2-Clause, maintained successor to CrackMapExec; venv
`/opt/netexec`) is the swiss-army knife for the internal-network / AD gap. It
speaks SMB, LDAP, WinRM, MSSQL, SSH, FTP, RDP, VNC and WMI over normal TCP
(impacket) — no raw sockets, so it runs as the unprivileged executor. Protocol
is the first argument: `nxc <protocol> <target> [options]`.

## Hard gates (read before running anything)

1. **Authorization + scope**: run only against hosts/subnets explicitly in the
   task's authorized internal scope. NetExec acts on targets (auth attempts,
   enumeration, and with the right flags, command execution) — it is not passive
   recon. Never point it outside scope or at production auth you were not asked
   to test.
2. **Spraying is loud and locks accounts**. Respect the engagement's lockout
   policy: one password across many users at most, never many passwords per user
   unless the brief authorizes it, and honour `--continue-on-success` only when
   told to. Prefer validating known/cracked creds over blind spraying.
3. **No command execution** (`-x`, `-X`, `--sam`, `--lsa`, `--ntds`, module
   actions that write) unless the brief authorizes post-exploitation on that
   host. Enumerate first; escalate only with explicit go-ahead.
4. Credentials come from the task vault. Never echo passwords/hashes in output;
   cite them by reference in findings.

## Canonical workflow

```
# 1. unauthenticated surface: who answers SMB, signing, null/guest
nxc smb 10.0.0.0/24
nxc smb 10.0.0.0/24 -u '' -p ''            # null session
nxc smb 10.0.0.0/24 -u guest -p ''         # guest

# 2. enumerate with a valid cred (password or NT hash)
nxc smb dc01 -u user -p 'Pass' --shares --users --groups --pass-pol --loggedon-users
nxc ldap dc01 -u user -p 'Pass' --bloodhound --collection All   # feeds BloodHound (see roadmap)

# 3. validate creds across the subnet (NOT a blind spray)
nxc smb 10.0.0.0/24 -u user -p 'Pass'      # (+) = valid, (Pwn3d!) = admin

# 4. protocol pivots
nxc winrm host -u user -p 'Pass'
nxc mssql host -u user -p 'Pass' --local-auth
nxc ssh  host -u user -p 'Pass'
```

- `(Pwn3d!)` marks admin access — a finding in itself; capture evidence, do not
  immediately dump unless authorized.
- `--shares` readable/writable shares, `--pass-pol` lockout threshold (check it
  BEFORE any spray), `-M <module>` for modules (`nxc smb -L` lists them).
- The `--bloodhound` LDAP collector produces data for BloodHound ingestion when
  that platform is added (roadmap); until then the JSON/zip is still useful
  evidence of the AD graph.

## Output discipline

Write per-host results and any collected artifacts under `/app/data/<task>/`.
In findings cite protocol + host + exact capability proven (e.g. "SMB signing
not required on dc01", "valid domain creds grant local admin on ws05"), with the
nxc line as evidence. Record discovered hosts/users/shares as facts in the
knowledge graph.
