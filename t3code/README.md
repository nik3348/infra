# t3code — T3 Code coding-agent server

Compose project `t3code`. Runs the [T3 Code](https://t3.codes) server
(`wodby/t3code` image) so you can drive coding agents (Codex, Claude Code,
OpenCode) on this box from your PC or phone.

## Access — native T3 Connect (no public ports)

- Remote access uses **T3 Connect**: T3 Code downloads/manages a `cloudflared`
  tunnel (outbound TCP/UDP 7844 to Cloudflare) and links this environment to
  your T3 account. Other devices sign in to the same account (desktop app,
  mobile app, `app.t3.codes`) and the machine appears automatically.
- The host port is bound to loopback only: `127.0.0.1:3773` — not published
  through Traefik/Cloudflare, not on the `edge` network.
- T3 Connect is **not** enabled until you link the account (one-time):

      docker exec -it t3code t3 connect --headless      # prints URL + code; approve on any device
      docker compose -f /home/ubuntu/infra/t3code/compose.yaml restart t3code

  Verify: `docker exec t3code t3 connect status` shows desired/authenticated/
  linked; logs at `/home/ubuntu/t3code-data/.t3/userdata/logs/relay-client.ndjson`.
- Optional device approval: Settings → Sharing & access → *Require approval for
  new devices*; revoke devices in Settings or with
  `t3 auth connect-device revoke <code>`.
- LAN/direct pairing is off (only loopback is reachable from outside the
  container anyway).

## Data (`/home/ubuntu/t3code-data` → `/data`)

- `projects/` — default working directory (`~/projects` in container)
- `.t3/` — single SQLite DB (projects, threads, messages), config, runtime,
  relay/cloudflared state, logs
- agent sign-ins (`.codex`, `.claude`, opencode auth), `.ssh` (git credentials),
  `.local` (npm global installs). Everything outside `/data` resets on restart.
- Directory must be owned by uid `1000` (`sudo chown 1000:1000
  /home/ubuntu/t3code-data`). Manage repos from inside the container, e.g.
  `docker exec -u 1000 -it t3code git clone <url> /data/projects/<repo>`.
- **No backup by design**: projects are versioned with git; `.t3` state is
  local-only. The box backup script does not include this directory.

## Agents

Codex and OpenCode are bundled; Claude Code downloads itself to the volume on
first start. Sign in via the T3 Code UI (Settings → Providers) or:

    docker exec -it t3code codex login
    docker exec -it t3code claude auth login
    docker exec -it t3code opencode auth login

Logins persist in `/data`. Agents can read env/files inside the container
only; no host secrets (infra repo, ssh keys, docker socket) are mounted.
New threads default to Full access (no approval prompts; container is the
boundary).

## Notes

- Sandboxed Codex modes and the built-in browser need unprivileged user
  namespaces; this kernel restricts them (`apparmor_restrict_unprivileged_userns=1`).
  Use Full access threads, or set `T3CODE_SERVER_BROWSER_SANDBOX=0` to run the
  browser without Chrome's sandbox (weaker isolation).
- Limits: `mem_limit: 4g`, `pids_limit: 1024`, `cap_drop: ALL`,
  `no-new-privileges`. Disk shares the box's 45G root filesystem (watch
  `docker exec t3code df -h /data`).
- Health: `curl -fsS http://127.0.0.1:3773/.well-known/t3/environment`;
  container healthcheck uses node fetch against the same endpoint.
- Image is pinned by version + digest; bump via `docs/runbooks/update-images.md`.
