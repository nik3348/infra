# syntax=docker/dockerfile:1
# T3 Code server image built in-repo so T3 / provider versions are ours to pin.
# Base is pinned to the node:24.24.0-trixie-slim index digest (refresh via
# `docker pull node:24.24.0-trixie-slim` + `docker inspect --format '{{index .RepoDigests 0}}'`).

FROM node:24.24.0-trixie-slim@sha256:fc3d17e5f2086c620cceb5410af6a7b1e44e6e3079865fbd991101784c896fe6

ARG TARGETARCH
ARG T3_VERSION=0.1.17
ARG CODEX_VERSION=0.180.0
ARG OPENCODE_VERSION=1.19.6

ENV DEBIAN_FRONTEND=noninteractive \
    HOME=/data \
    NPM_CONFIG_PREFIX=/data/.local \
    PATH=/data/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    SHELL=/bin/bash \
    T3CODE_HOST=0.0.0.0 \
    T3CODE_PORT=3773 \
    CODEX_VERSION=${CODEX_VERSION} \
    OPENCODE_VERSION=${OPENCODE_VERSION}

RUN apt-get update && apt-get install -y --no-install-recommends \
        bash ca-certificates curl git jq less make openssh-client procps python3 \
        ripgrep tini unzip \
        fontconfig fonts-liberation \
        libasound2t64 libatk-bridge2.0-0t64 libatk1.0-0t64 libatspi2.0-0t64 \
        libdbus-1-3 libexpat1 libgbm1 libglib2.0-0t64 libnss3 libx11-6 libxcb1 \
        libxcomposite1 libxdamage1 libxext6 libxfixes3 libxkbcommon0 libxrandr2 \
    && rm -rf /var/lib/apt/lists/*

# Install the T3 Code CLI from the checksum-verified GitHub release tarball.
RUN set -eu; \
    case "${TARGETARCH}" in \
      amd64) arch=x64 ;; \
      arm64) arch=arm64 ;; \
      *) echo "Unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    archive="t3-${T3_VERSION}-linux-${arch}.tar.gz"; \
    url="https://github.com/pingdotgg/t3code/releases/download/v${T3_VERSION}"; \
    tmp="$(mktemp -d)"; \
    curl -fsSL --retry 3 -o "${tmp}/${archive}" "${url}/${archive}"; \
    curl -fsSL --retry 3 -o "${tmp}/SHA256SUMS" "${url}/SHA256SUMS"; \
    (cd "${tmp}" && grep -E "[[:space:]]\*?${archive}\$" SHA256SUMS | sha256sum -c -); \
    mkdir -p /opt/t3code; \
    tar -xzof "${tmp}/${archive}" --strip-components=1 -C /opt/t3code; \
    rm -rf "${tmp}"; \
    ln -s /opt/t3code/t3 /usr/local/bin/t3

COPY docker-entrypoint.sh /docker-entrypoint.sh
COPY install-claude-code /usr/local/bin/install-claude-code
COPY t3-pairing-link /usr/local/bin/t3-pairing-link
RUN chmod 755 /docker-entrypoint.sh /usr/local/bin/install-claude-code /usr/local/bin/t3-pairing-link \
    && usermod --home /data --shell /bin/bash node \
    && mkdir -p /data && chown node:node /data

USER node
WORKDIR /data
EXPOSE 3773
VOLUME ["/data"]

ENTRYPOINT ["/usr/bin/tini", "--", "/docker-entrypoint.sh"]
CMD ["t3", "serve"]
