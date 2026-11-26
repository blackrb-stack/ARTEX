# Patch msfmcpd's HTTP transport to honor MSF_MCP_ALLOWED_HOSTS.
#
# Upstream (lib/msf/core/mcp/server.rb) constructs the mcp gem's
# StreamableHTTPTransport with dns_rebinding_protection left ON and no
# allowed_hosts, so any Host header that isn't loopback gets 403
# "Forbidden: Invalid Host header". ARTEX dials this sidecar by its compose
# name (http://msf:9001/mcp), so we must allow "msf". Upstream exposes no
# knob for it; the gem itself supports allowed_hosts: [...] fine.
#
# Done as a Ruby file (not sed) because the replacement text mixes single and
# double quotes, which is miserable to nest inside a Dockerfile RUN.
path = '/usr/share/metasploit-framework/lib/msf/core/mcp/server.rb'
src = File.read(path)
needle = 'StreamableHTTPTransport.new(@mcp_server)'
replacement = 'StreamableHTTPTransport.new(@mcp_server, ' \
  'allowed_hosts: (ENV["MSF_MCP_ALLOWED_HOSTS"] || "").split(",").map(&:strip))'
raise 'transport construction not found in server.rb' unless src.include?(needle)
raise 'already patched' if src.include?('MSF_MCP_ALLOWED_HOSTS')
File.write(path, src.sub(needle, replacement))
puts "patched #{path}"
