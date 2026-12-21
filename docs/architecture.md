# Architecture

Public ingress and services for `nicklaijy.com` on the Oracle Cloud box
(`213.35.110.198`, Oracle region Singapore, Ubuntu 24.04 arm64).

## Request flow

```mermaid
flowchart LR
    U[Browser / client] -->|HTTPS<br/>public TLS terminates here| CF[Cloudflare edge]
    CF -->|proxied CNAME| TUN[Cloudflare Tunnel<br/>df776f0b-37d3-42f9-989d-45da464173c5]
    TUN -->|outbound-only connector| CFD[cloudflared<br/>edge stack]
    CFD -->|https://traefik:443<br/>Origin CA cert, noTLSVerify| TR[traefik<br/>edge stack]
    TR -->|Host nicklaijy.com| CADDY[caddy :80<br/>site stack]
    TR -->|Host grafana.nicklaijy.com| GRAF[grafana :3000<br/>monitoring stack]
    TR -. Docker provider<br/>via socket proxy .-> DSU[(docker.sock read-only)]
```

Text form: `Browser → Cloudflare (TLS) → Cloudflare Tunnel → cloudflared →
Traefik :443 → container chosen by Traefik router labels → Caddy / Grafana /
future services`.

## DNS and Cloudflare Tunnel

- DNS records (Cloudflare, proxied orange-cloud) point at the tunnel:

        CNAME  nicklaijy.com     → df776f0b-37d3-42f9-989d-45da464173c5.cfargotunnel.com
        CNAME  *.nicklaijy.com   → df776f0b-37d3-42f9-989d-45da464173c5.cfargotunnel.com

- Tunnel ingress is **remotely managed** in the Cloudflare dashboard
  (`networks → tunnels`): both `nicklaijy.com` and `*.nicklaijy.com` route to
  `https://traefik:443` with `originRequest.noTLSVerify: true`, plus a
  catch-all `http_status:404`. New subdomains need no Cloudflare changes —
  only Traefik labels on the container.
- `cloudflared` (edge stack) reads `TUNNEL_TOKEN` from `edge/.env`
  (untracked, mode 600); it is the sole public ingress path.
- Traefik's cert on the `cloudflared → traefik` hop is a Cloudflare Origin CA
  cert (`edge/certs/origin.pem`, key `origin.key` untracked). Browsers never
  see it; public TLS is terminated at Cloudflare.
- `grafana.nicklaijy.com` additionally sits behind Cloudflare Access
  (`voidstack.cloudflareaccess.com`), which redirects before traffic reaches
  Grafana.

## Traefik / edge stack

- Static config: `edge/traefik.yml` — entrypoints `web :80`, `websecure :443`,
  `traefik :8080` (dashboard/API/ping, container-network only). No host ports
  are published.
- Docker provider discovers containers through `docker-socket-proxy`
  (tecnativa, read-only API on the internal network; only read endpoints
  enabled). Routes come from `traefik.http.routers.*` labels on each
  container.
- Dynamic file provider `edge/dynamic/middlewares.yml` defines
  `security-headers@file` (used by the apex site router) and the Origin CA
  certificate for the TLS store.
- Healthcheck: `wget http://127.0.0.1:8080/ping`.
- Adding a service: see `edge/ADDING_A_SERVICE.md`.

## Live routes

| Host                    | Container | Port | Stack        | Notes                                                              |
|-------------------------|-----------|------|--------------|--------------------------------------------------------------------|
| `nicklaijy.com`         | caddy     | 80   | `site`       | Static placeholder page (`site/html/index.html`), `security-headers@file` |
| `grafana.nicklaijy.com` | grafana   | 3000 | `monitoring` | Cloudflare Access gated                                            |

Prometheus and node-exporter are internal to `monitoring` only (Prometheus
bound to `127.0.0.1:9090`, not routed through Traefik). The only host-level
listeners besides SSH are `127.0.0.1:9090` (Prometheus).

## Stacks and networks

| Folder         | Compose project | Services                                 | Stateful volumes                                                      |
|----------------|-----------------|------------------------------------------|-----------------------------------------------------------------------|
| `edge/`        | `edge`          | `cloudflared`, `traefik`, `docker-socket-proxy` | none (config + `edge/.env` + certs on disk)                    |
| `site/`        | `site`          | `caddy`                                  | none                                                                  |
| `monitoring/`  | `monitoring`    | `grafana`, `prometheus`, `node-exporter` | `monitoring_grafana_data`, `monitoring_prometheus_data` (TSDB, 30d retention) |

Each folder is its own Compose project (project name = folder name). The
`edge` project **creates** the shared user-defined bridge network `edge`;
`site` and `monitoring` reference it as `external: true` and must come up
after it (`make up` handles the ordering).

## Operations

- Bring-up / teardown / status: `make up`, `make status`, `make down` from the
  repo root (see `README.md`).
- Image updates: `docs/runbooks/update-images.md`.
- Tunnel token rotation: `docs/runbooks/rotate-tunnel-token.md`.
- Backup and restore: `docs/runbooks/backup-restore-monitoring.md`.
- Public-repo hygiene: never commit `edge/.env`, `edge/certs/*.key`,
  `edge/certs/*.csr`, or `*.bak-*` (covered by `.gitignore`s).
  `edge/certs/origin.pem` is a public certificate and is tracked.
