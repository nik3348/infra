# edge — shared ingress stack

Compose project `edge`. Owns public ingress for the whole box and creates the
shared `edge` Docker network that every service stack attaches to.

## Services

| Service               | Role                                                        | Host ports |
|-----------------------|-------------------------------------------------------------|------------|
| `cloudflared`         | Cloudflare Tunnel connector (sole public ingress)           | none       |
| `traefik`             | Reverse proxy / router; Docker label provider               | none       |
| `docker-socket-proxy` | Read-only Docker API for Traefik (`2375` internal only)     | none       |

## Files

- `docker-compose.yml` — the three services above; declares network `edge`.
- `traefik.yml` — Traefik static config: entrypoints `web :80`,
  `websecure :443`, `traefik :8080` (dashboard/API/ping, internal only); ping;
  Docker provider pointed at `tcp://docker-socket-proxy:2375`.
- `dynamic/middlewares.yml` — `security-headers@file` middleware + Cloudflare
  Origin CA cert for the `cloudflared → traefik` hop.
- `certs/origin.pem` — public Origin CA cert (tracked);
  `certs/origin.key` / `certs/origin.csr` are untracked (`gitignored`).
- `.env` — `TUNNEL_TOKEN` for cloudflared (untracked, mode 600).
  `.env.example` is the tracked template (see
  [docs/runbooks/rotate-tunnel-token.md](../docs/runbooks/rotate-tunnel-token.md)).
- `ADDING_A_SERVICE.md` — how to expose a new service on a subdomain.

## Operations

    cd /home/ubuntu/infra
    make up            # or: cd edge && docker compose up -d --remove-orphans
    make status
    docker logs cloudflared | tail
    docker exec traefik wget -qO- http://127.0.0.1:8080/api/http/routers

Healthchecks: `cloudflared tunnel --metrics 0.0.0.0:20241 ready` (proves the
tunnel has live connections to Cloudflare), Traefik `/ping`, socket-proxy
`/version`.

Request flow, DNS, tunnel ingress and routing table:
[docs/architecture.md](../docs/architecture.md).
