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

if ! command -v opencode >/dev/null 2>&1; then
    echo "Installing OpenCode ${OPENCODE_VERSION:-latest} into ${HOME}/.local" >&2
    npm install -g --prefix "${HOME}/.local" --no-fund --no-audit \
        "opencode-ai@${OPENCODE_VERSION:-latest}" \
        || echo "WARNING: initial OpenCode install failed; install from the T3 UI later" >&2
fi

# Claude Code must not block server start; it installs into the volume and self-updates.
if ! command -v claude >/dev/null 2>&1; then
    (install-claude-code &)
fi

exec "$@"
