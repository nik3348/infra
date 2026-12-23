#!/usr/bin/env bash
# Entrypoint: prepare the persistent volume, make in-container updates work, then exec the command.

set -euo pipefail

export HOME="${HOME:-/data}"
export PATH="${HOME}/.local/bin:${PATH}"

mkdir -p "${HOME}/projects" "${HOME}/.local/bin"
cd "${HOME}/projects"

# Put the t3 launcher on the writable volume (first in PATH). `t3 update` repoints this
# launcher and stores newer runtimes under ~/.t3/runtime/versions on the volume, so
# in-container T3 updates persist across container recreates.
if [[ ! -e "${HOME}/.local/bin/t3" && ! -L "${HOME}/.local/bin/t3" ]]; then
    ln -s /opt/t3code/t3 "${HOME}/.local/bin/t3"
fi

# Providers live in the writable volume prefix so T3's in-app Update buttons
# (npm install -g --prefix <prefix> ...) work as uid 1000 and updates persist.
if ! command -v codex >/dev/null 2>&1; then
    echo "Installing Codex CLI ${CODEX_VERSION:-latest} into ${HOME}/.local" >&2
    npm install -g --prefix "${HOME}/.local" --no-fund --no-audit \
        --allow-scripts=@openai/codex "@openai/codex@${CODEX_VERSION:-latest}" \
        || echo "WARNING: initial Codex CLI install failed; install from the T3 UI later" >&2
fi

# OpenCode 2.x ships as @opencode/cli (full T3 support); 1.x (opencode-ai) is only
# "Limited support" in T3 Code. Bootstrap 2.x, replacing a legacy 1.x install on the volume.
if [[ ! -d "${HOME}/.local/lib/node_modules/@opencode/cli" ]]; then
    if command -v opencode >/dev/null 2>&1; then
        echo "Replacing legacy OpenCode 1.x with @opencode/cli ${OPENCODE_VERSION:-latest}" >&2
        npm uninstall -g --prefix "${HOME}/.local" opencode-ai || true
    else
        echo "Installing OpenCode ${OPENCODE_VERSION:-latest} (@opencode/cli) into ${HOME}/.local" >&2
    fi
    npm install -g --prefix "${HOME}/.local" --no-fund --no-audit \
        --allow-scripts=@opencode/cli "@opencode/cli@${OPENCODE_VERSION:-latest}" \
        || echo "WARNING: initial OpenCode install failed; install from the T3 UI later" >&2
fi

# Claude Code must not block server start; it installs into the volume and self-updates.
if ! command -v claude >/dev/null 2>&1; then
    (install-claude-code &)
fi

exec "$@"
