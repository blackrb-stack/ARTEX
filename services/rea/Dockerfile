# rea sidecar for ARTEX: "Reverse Engineer Anything" (morluto/rea, npm
# `rea-agents`) serving its MCP catalog over Streamable HTTP on :9002/mcp.
# The Ghidra provider needs an existing Ghidra >= 12.2 running on JDK 25
# (verified pairing: Ghidra 12.2 + JDK 25; the provider bridge calls the
# 4-arg PrototypeModel.getStorageLocations that only 12.2 has).
#
# Base: Debian bookworm (glibc) — Ghidra ships glibc native components, so
# musl/alpine images are not usable; node 24 satisfies rea's engines range
# (^24.22.1).
FROM node:24-bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates \
      curl \
      unzip \
      file \
      procps \
 && rm -rf /var/lib/apt/lists/*

# Temurin JDK 25 (Ghidra 12.2's required runtime; no bookworm apt package).
ARG JDK_URL=https://github.com/adoptium/temurin25-binaries/releases/download/jdk-25.0.5.1%2B2/OpenJDK25U-jdk_x64_linux_hotspot_25.0.5.1_2.tar.gz
RUN curl -fsSL "$JDK_URL" -o /tmp/jdk.tgz \
 && mkdir -p /opt/java \
 && tar -xzf /tmp/jdk.tgz -C /opt/java --strip-components=1 \
 && rm /tmp/jdk.tgz \
 && /opt/java/bin/java -version
ENV JAVA_HOME=/opt/java
ENV PATH=/opt/java/bin:$PATH

# Ghidra 12.2 (543 MB zip). GHIDRA_INSTALL_DIR is what rea's doctor and the
# Ghidra provider resolve; the zip unpacks to exactly this directory name.
ARG GHIDRA_URL=https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_12.2_build/ghidra_12.2_PUBLIC_20261016.zip
RUN curl -fsSL "$GHIDRA_URL" -o /tmp/ghidra.zip \
 && unzip -q /tmp/ghidra.zip -d /opt \
 && rm /tmp/ghidra.zip \
 && test -x /opt/ghidra_12.2_PUBLIC/support/analyzeHeadless
ENV GHIDRA_INSTALL_DIR=/opt/ghidra_12.2_PUBLIC

# Pin the exact version ARTEX's rea skill was written against.
RUN npm install -g rea-agents@6.10.1 && rea --version

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 9002

ENTRYPOINT ["/entrypoint.sh"]
