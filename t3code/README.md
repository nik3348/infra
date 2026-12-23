# t3code — T3 Code coding-agent server

Compose project `t3code`. Runs the [T3 Code](https://t3.codes) server on this
box from an image **we build ourselves** (`./Dockerfile`), so T3 and the agent
CLIs are versioned by us and can be updated in place.

## Image

- Base: `node:24.24.0-trixie-slim`, pinned by digest in `Dockerfile`; apt
  runtime deps (git, openssh-client, ripgrep, tini, Chrome runtime libraries,
  fonts, …) mirroring what T3 needs.
- **T3 Code** from the checksum-verified GitHub release tarball
  (`T3_VERSION`, currently `0.1.17`), installed at `/opt/t3code` with
  `/usr/local/bin/t3` as fallback launcher.
- **No provider CLIs are baked into `/usr/local`** — that is what made the
  old Wodby image fail in-app updates. On first start the entrypoint installs
  **Codex** (`CODEX_VERSION`, currently `0.180.0`) and **OpenCode**
  (`OPENCODE_VERSION`, currently `2.6.7`, package `@opencode/cli`) with npm
  into the writable volume prefix `/data/.local`, and installs **Claude Code**
  into the volume in the background. OpenCode 1.x (`opencode-ai`) is limited
  support in T3 Code; the entrypoint replaces a legacy 1.x install with
  `@opencode/cli` 2.x (which converts the shared OpenCode DB on first run).
- Entrypoint (`docker-entrypoint.sh`): creates `~/projects`, creates the `t3`
  launcher at `/data/.local/bin/t3` (first in `PATH`), bootstraps missing
  providers, then execs `t3 serve`. Safe to rebuild/recreate; state stays on
  the volume.
- Build/update: `make build` (also run by `make up`), then
  `docker compose -f t3code/compose.yaml up -d`. First boot on a fresh volume
  needs outbound internet (npm/GitHub/Anthropic); health `start_period` is
  120s.

## Access — native T3 Connect (no public ports)

- Remote access uses **T3 Connect**: T3 runs a managed `cloudflared` tunnel
  (outbound QUIC to Cloudflare) and links this environment to your T3 account.
  Other devices signed in to the same account (desktop/mobile app,
  `app.t3.codes`) see it automatically.
- Host port is loopback only: `127.0.0.1:3773` — not on `edge`, no Traefik
  route, no public exposure.
- T3 Connect is already linked (auth lives on the volume). If linking again:

      docker exec -it t3code t3 connect --headless     # prints URL + code; approve on any device
      docker exec t3code t3 connect status             # linked / reachable / tunnel

- Pair a browser/app directly: `docker exec -it t3code t3-pairing-link`
  (one-time link, 5 min). Manage sessions in the app (Settings → Sharing &
  access) or `t3 auth ...`.

## Updating inside the container

These work without rebuilding the image and persist on
`/home/ubuntu/t3code-data`:

- **T3 Code:** `docker exec -it t3code t3 update [version]` — downloads a new
  runtime into `~/.t3/runtime/versions/` and repoints `/data/.local/bin/t3`
  (first in `PATH`), so subsequent starts use it too. To return to the
  image-pinned version, remove `/home/ubuntu/t3code-data/.local/bin/t3` (sudo)
  and recreate the container.
- **Codex / OpenCode:** T3's in-app Update buttons now work (T3 runs
  `npm install -g --prefix /data/.local ...` as uid 1000). Or manually:
  `docker exec t3code npm install -g @openai/codex@latest` and
  `docker exec t3code npm install -g @opencode/cli@latest`. Binaries land in
  `/data/.local/bin`. Note: a volume-level launcher overrides a newly baked
  image version of the same CLI. T3's Update button upgrades 1.x without
  switching to 2.x — switch manually with
  `docker exec t3code npm uninstall -g opencode-ai && docker exec t3code npm install -g @opencode/cli`.
- **Claude Code:** self-updates in `/data/.local`; reinstall with
  `docker exec t3code install-claude-code`.
- **Baked versions / base OS:** edit `T3_VERSION` / `CODEX_VERSION` /
  `OPENCODE_VERSION` in `compose.yaml` (and base digest in `Dockerfile` if
  wanted), then `make build` and recreate.

## Data (`/home/ubuntu/t3code-data` → `/data`)

- `projects/` — default working directory (`~/projects` in container)
- `.t3/` — single SQLite DB (projects, threads, messages), config, runtime
  versions, T3 Connect / cloudflared state, logs
- `.local/` — Codex, OpenCode, Claude Code binaries + the `t3` launcher
- agent sign-ins (`.codex`, `.claude`, opencode auth), `.ssh`, `.npm` cache.
  Everything outside `/data` resets on recreate.
- Directory must be owned by uid `1000` (`opc` on host; host `ubuntu` is 1001).
  Clone repos from inside the container (`docker exec -u 1000 -it t3code git
  clone <url> /data/projects/<repo>`) or use `sudo` on the host.
- **No backup by design**: projects are git-versioned; local `.t3` state is
  not in the nightly backup.

## Agents & notes

- Sign in via the T3 Code UI (Settings → Providers) or container CLI:
  `docker exec -it t3code codex login`, `claude auth login`,
  `opencode auth login`.
- No host secrets are mounted (infra repo, host SSH keys, docker socket all
  absent). `cap_drop: ALL`, `no-new-privileges`, `mem_limit: 4g`,
  `pids_limit: 1024`; healthcheck hits `127.0.0.1:3773/.well-known/t3/environment`.
- Sandboxed Codex modes and T3's built-in browser need unprivileged user
  namespaces, which this kernel restricts (`apparmor_restrict_unprivileged_userns=1`).
  Use Full-access threads (default), or set `T3CODE_SERVER_BROWSER_SANDBOX=0`
  for a browser without Chrome's sandbox.
- Disk shares the box's root filesystem (watch `docker exec t3code df -h /data`).
