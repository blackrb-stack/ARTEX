---
name: impacket
description: "Invoke this skill when an authorized internal-network or Active Directory engagement needs protocol-level work over SMB, LDAP, Kerberos, MSSQL, WMI or DCOM: share/user/SID enumeration, Kerberos user-enumeration and roasting (AS-REP, Kerberoast), credential/secret dumping after a foothold, and authenticated command execution. Impacket's example scripts (impacket-* on PATH) are installed in the image and run over ordinary TCP as the unprivileged executor."
---

# impacket: internal-network and Active Directory scripting

Impacket (installed in its own venv `/opt/impacket`; the example scripts are on
PATH as `impacket-<name>`) is the battle-tested library + script suite for
Windows/AD protocols over normal TCP (no raw sockets, runs as the unprivileged
executor). Use it for the internal-network / AD gap. License: Apache-1.1-style
(Fortra/SecureAuth) — keep the attribution notice in any redistributed build.

(NetExec/CrackMapExec is the higher-level sweeper built on top of impacket; it
is deferred in this image due to a git-dependency install issue. Impacket gives
you the same core capabilities at the script level.)

## Hard gates (read before running anything)

1. **Authorization + scope**: run only against hosts/accounts explicitly in the
   task's authorized internal scope. These scripts authenticate to and act on
   targets — they are not passive recon.
2. **Credentials from the task vault**; never echo passwords/hashes/tickets in
   output — cite them by reference in findings. Use `-hashes LM:NT` for
   pass-the-hash, `-k`/`KRB5CCNAME` for tickets.
3. **Lockout policy**: no blind password spraying. Validate known/cracked creds;
   if spraying is authorized, respect the lockout threshold (enumerate it first,
   e.g. via `impacket-samrdump` / a policy read) and keep to one password across
   users.
4. **Command execution** (psexec/wmiexec/smbexec/dcomexec) and secret dumping
   (secretsdump) are post-exploitation — only on hosts the brief authorizes.
   Enumerate first, escalate with explicit go-ahead.

## Common scripts and workflow

```
# SMB: shares / files with a valid cred (or null)
impacket-smbclient 'DOMAIN/user:Pass@host'
impacket-lookupsid 'DOMAIN/user:Pass@host'          # RID cycling -> users/groups
impacket-samrdump  'DOMAIN/user:Pass@host'          # users + password policy

# Kerberos pre-auth attacks (need just a user list or a valid cred)
impacket-GetNPUsers  DOMAIN/ -usersfile users.txt -no-pass   # AS-REP roastable
impacket-GetUserSPNs DOMAIN/user:Pass -request                # Kerberoast (SPN TGS)

# post-foothold: dump secrets / run commands (authorized hosts only)
impacket-secretsdump 'DOMAIN/user:Pass@host'                  # SAM/LSA/NTDS
impacket-psexec   'DOMAIN/user:Pass@host'                     # SYSTEM shell (loud)
impacket-wmiexec  'DOMAIN/user:Pass@host'                     # quieter exec
impacket-smbexec  'DOMAIN/user:Pass@host'

# relay (only when the brief authorizes active relay)
impacket-ntlmrelayx -tf targets.txt -smb2support
```

- Pass-the-hash: append `-hashes :<NThash>`; Kerberos: `-k -no-pass` with a ccache.
- A roastable hash / crackable ticket is a finding on its own — capture it,
  crack offline with the hashcat/john skills, and report the privilege it yields.
- `impacket-secretsdump` on a DC (NTDS) is high-impact — only with explicit
  authorization; prefer `-just-dc-user <user>` over a full dump when possible.

## Output discipline

Write per-host results and any artifacts under `/app/data/<task>/`. In findings
cite script + host + exact capability proven (e.g. "AS-REP roastable: svc_sql",
"local admin via PtH on ws05", "SMB signing not required on dc01"), with the
impacket command as evidence. Record discovered hosts/users/SPNs/shares as facts
in the knowledge graph.
