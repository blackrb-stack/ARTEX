# Metasploit sidecar for ARTEX: runs msfrpcd + msfmcpd (the upstream MCP server
# shipped inside metasploit-framework since 6.4.x) and exposes MCP over
# Streamable HTTP on :9001/mcp. Kept out of artex:local on purpose.
#
# Base: kali-rolling. Rapid7's own apt repo (apt.metasploit.com) only publishes
# dists for EOL Ubuntu/Debian codenames (xenial..buster) and 403s on anything
# newer, so the Kali package is the maintained apt route. The Kali .deb installs
# the whole framework tree (lib/, config/, modules/, and the vendored gem bundle
# incl. `mcp (1.9.0)`), but its .install list omits the `msfmcpd` binstub, so we
# copy the upstream script in below — the library code (lib/msf/core/mcp) is
# already part of the package.
FROM kalilinux/kali-rolling

ENV DEBIAN_FRONTEND=noninteractive

# apt.kali.org currently has NO A record (verified via Google/Cloudflare DNS),
# so the image's default sources fail. mirror.freedif.org is an official Kali
# mirror (pkg.kali.org/mirrors) and serves kali-rolling; pin it explicitly.
RUN printf 'deb http://mirror.freedif.org/kali kali-rolling main contrib non-free non-free-firmware\n' > /etc/apt/sources.list \
 && rm -f /etc/apt/sources.list.d/* \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
      metasploit-framework \
      postgresql \
      openssl \
      ca-certificates \
      curl \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/*

# The Kali install keeps the framework tree here; .bundle/config inside pins the
# vendored gems. Scripts are run from this directory (that is how Kali's own
# wrappers work), and BUNDLE_GEMFILE makes `require 'bundler/setup'` resolve no
# matter the caller's cwd.
WORKDIR /usr/share/metasploit-framework
ENV BUNDLE_GEMFILE=/usr/share/metasploit-framework/Gemfile

# Restore the msfmcpd binstub (verbatim upstream copy; see msfmcpd next to this
# Dockerfile). Verify: it must boot and print a version.
COPY msfmcpd ./msfmcpd

# msfmcpd builds the MCP HTTP transport with the mcp gem's DNS-rebinding
# protection left ON and no allowed_hosts, so it rejects any Host that is not
# loopback — ARTEX dials this sidecar as http://msf:9001 and gets 403 "Invalid
# Host header". Upstream exposes no knob for it, so teach the transport to read
# MSF_MCP_ALLOWED_HOSTS (comma-separated) here. Bearer-token auth
# (BearerAuth middleware) is untouched and still guards every request.
COPY patch_transport.rb /tmp/patch_transport.rb
RUN ruby /tmp/patch_transport.rb \
 && grep -q 'MSF_MCP_ALLOWED_HOSTS' lib/msf/core/mcp/server.rb \
 && rm /tmp/patch_transport.rb

RUN chmod +x ./msfmcpd ./msfrpc ./msfrpcd ./msfconsole ./msfdb \
 && ./msfmcpd --version \
 && ./msfconsole --version

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# MCP (Streamable HTTP) only. msfrpcd binds 127.0.0.1:55553 inside this
# container and is never reachable from outside it.
EXPOSE 9001

ENTRYPOINT ["/entrypoint.sh"]
