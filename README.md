# edge — ingress stack for nicklaijy.com

This is the **shared ingress/platform stack** for the Oracle box. It owns
Cloudflare Tunnel, Traefik, and the `edge` Docker network that every public
service joins. Application stacks live in their own directories/stacks and
plug into `edge` as an external network.

## Request flow

```
Browser / client
      │  HTTPS (TLS terminates at Cloudflare)
      ▼
Cloudflare edge  ──►  Cloudflare Tunnel (id df776f0b-37d3-42f9-989d-45da464173c5)
                              │  outbound-only connection from cloudflared
                              ▼
                      cloudflared (container, `edge` network, TUNNEL_TOKEN from .env)
                              │  https://traefik:443  (noTLSVerify; Origin CA cert)
                              ▼
                          traefik (container, `edge` network, :443 / :80)
                              │  Docker provider reads container labels via
                              │  docker-socket-proxy (read-only socket)
              ┌───────────────┼────────────────────────┐
              ▼               ▼                        ▼
        caddy (site)     grafana (monitoring)      future services
        /srv → :80       :3000 (stack in          (any container with
                          ../server-monitoring)    Traefik labels on `edge`)
```

DNS (Cloudflare, proxied orange-cloud):

    CNAME  nicklaijy.com     → df776f0b-37d3-42f9-989d-45da464173c5.cfargotunnel.com
    CNAME  *.nicklaijy.com   → df776f0b-37d3-42f9-989d-45da464173c5.cfargotunnel.com

Tunnel ingress (remotely managed in the Cloudflare dashboard): both
`nicklaijy.com` and `*.nicklaijy.com` → `https://traefik:443`
(`noTLSVerify: true`), plus a catch-all `http_status:404`. Traefik's own
cert on that hop is a Cloudflare Origin CA cert, not publicly trusted; real
public TLS is terminated at Cloudflare.

## Live routes (from Traefik's Docker provider)

| Host                   | Container | Port | Notes                                      |
|------------------------|-----------|------|--------------------------------------------|
| `nicklaijy.com`        | caddy     | 80   | Static placeholder site (`./site`), `security-headers@file` |
| `grafana.nicklaijy.com`| grafana   | 3000 | In `../server-monitoring`, gated behind Cloudflare Access |

Prometheus and node-exporter are internal to `../server-monitoring` only
(Prometheus bound to `127.0.0.1:9090`; not routed through Traefik).

## Containers in this stack (`docker compose` project `edge`)

| Service             | Role                                                        | Host ports |
|---------------------|-------------------------------------------------------------|------------|
| `cloudflared`       | Cloudflare Tunnel connector (sole public ingress)           | none       |
| `traefik`           | Reverse proxy / router, Docker label provider               | none       |
| `caddy`             | Serves `./site` as the apex static site                     | none       |
| `docker-socket-proxy` | Read-only Docker API for Traefik (discovery)              | none       |

No host ports are published. The only host listener besides SSH is
Prometheus at `127.0.0.1:9090` (monitoring stack). All containers sit on
the shared user-defined bridge network `edge` (created by this stack).

## Files

- `docker-compose.yml` — traefik, cloudflared, caddy, docker-socket-proxy
- `traefik.yml` — Traefik static config (entrypoints web/websecure/traefik, dashboard, ping)
- `dynamic/middlewares.yml` — file-provider middlewares (security headers) + Origin CA cert
- `certs/origin.pem` — Cloudflare Origin CA public cert (tracked); `certs/origin.key` is untracked
- `Caddyfile`, `site/index.html` — apex static site
- `.env` — `TUNNEL_TOKEN` (untracked, mode 600; read by cloudflared via `env_file`)
- `ADDING_A_SERVICE.md` — step-by-step for exposing a new service on a subdomain
- `.gitignore` — `*.bak-*`, `.env`, `certs/*.key`, `certs/*.csr`

## Related stacks

- `../server-monitoring` — grafana / prometheus / node-exporter; its compose
  joins `edge` as an external network and sets Traefik labels + `GF_*` env
  on grafana. Its own git repo tracks `git@github.com:nik3348/monitoring`.

## Rebuilding this stack

    cd /home/ubuntu/edge
    docker compose up -d --remove-orphans
    docker compose ps
    docker logs cloudflared | tail    # tunnel health / readiness

Adding a service: follow `ADDING_A_SERVICE.md`.
