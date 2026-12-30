# Architecture

Public ingress and services for `nicklaijy.com` on the Oracle Cloud box
(`213.35.110.198`, Oracle region Singapore, Ubuntu 24.04 arm64).

## Request flow

```mermaid
flowchart LR
    U[Browser / client] -->|HTTPS<br/>public TLS terminates here| CF[Cloudflare edge]
    CF -->|proxied CNAME| TUN[Cloudflare Tunnel<br/>df776f0b-37d3-42f9-989d-45da464173c5]
    TUN -->|outbound-only connector| CFD[cloudflared<br/>ingress stack]
    CFD -->|https://traefik:443<br/>Origin CA cert, noTLSVerify| TR[traefik<br/>ingress stack]
    TR -->|Host nicklaijy.com| CADDY[caddy :80<br/>portfolio stack]
    TR -. Docker provider<br/>via socket proxy .-> DSU[(docker.sock read-only)]
    TS[tailnet device] -->|WireGuard<br/>http://flagship.tail6d0584.ts.net:3000| GRAF[grafana :3000<br/>observability stack]
    TS -->|WireGuard<br/>http://flagship.tail6d0584.ts.net:9090| PROM[prometheus :9090<br/>observability stack]
```

Text form: `Browser → Cloudflare (TLS) → Cloudflare Tunnel → cloudflared →
Traefik :443 → container chosen by Traefik router labels → Caddy / future
services`. Observability is **off** this path entirely: tailnet devices reach
Grafana/Prometheus directly over WireGuard on the node's Tailscale IP.

## DNS and Cloudflare Tunnel

- DNS records (Cloudflare, proxied orange-cloud) point at the tunnel:

        CNAME  nicklaijy.com     → df776f0b-37d3-42f9-989d-45da464173c5.cfargotunnel.com
        CNAME  *.nicklaijy.com   → df776f0b-37d3-42f9-989d-45da464173c5.cfargotunnel.com

- Tunnel ingress is **remotely managed** in the Cloudflare dashboard
  (`networks → tunnels`): both `nicklaijy.com` and `*.nicklaijy.com` route to
  `https://traefik:443` with `originRequest.noTLSVerify: true`, plus a
  catch-all `http_status:404`. New subdomains need no Cloudflare changes —
  only Traefik labels on the container.
- `cloudflared` (ingress stack) reads `TUNNEL_TOKEN` from `ingress/.env`
  (untracked, mode 600); it is the sole public ingress path.
- Traefik's cert on the `cloudflared → traefik` hop is a Cloudflare Origin CA
  cert (`ingress/certs/origin.pem`, key `origin.key` untracked). Browsers never
  see it; public TLS is terminated at Cloudflare.
- Grafana/Prometheus are **not** published via Cloudflare at all: no Traefik
  router, no `edge` network attachment, ports bound only to the node's
  Tailscale IPv4 (`100.127.233.71`, `flagship.tail6d0584.ts.net`). Reached
  only from tailnet devices over WireGuard. (`grafana.nicklaijy.com` now
  404s at Traefik; its Cloudflare Access application was deleted via the
  Cloudflare API MCP.)

## Traefik / ingress stack

- Static config: `ingress/traefik.yml` — entrypoints `web :80`, `websecure :443`,
  `traefik :8080` (dashboard/API/ping, container-network only). No host ports
  are published.
- Docker provider discovers containers through `docker-socket-proxy`
  (tecnativa, read-only API on the internal network; only read endpoints
  enabled). Routes come from `traefik.http.routers.*` labels on each
  container.
- Dynamic file provider `ingress/dynamic/middlewares.yml` defines
  `security-headers@file` (used by the apex site router) and the Origin CA
  certificate for the TLS store.
- Healthcheck: `wget http://127.0.0.1:8080/ping`.
- Adding a service: see `ingress/ADDING_A_SERVICE.md`.

## Live routes

| Host                    | Container | Port | Stack        | Notes                                                              |
|-------------------------|-----------|------|--------------|--------------------------------------------------------------------|
| `nicklaijy.com`         | caddy     | 80   | `portfolio`       | Astro site image (`ghcr.io/nik3348/portfolio`), `security-headers@file` |

Tailnet-only (not routed through Traefik/Cloudflare; bound to
`100.127.233.71` on the host):

| Host                                       | Container  | Port | Stack           | Notes                         |
|--------------------------------------------|------------|------|-----------------|-------------------------------|
| `flagship.tail6d0584.ts.net:3000`          | grafana    | 3000 | `observability` | Grafana login still applies   |
| `flagship.tail6d0584.ts.net:9090`          | prometheus | 9090 | `observability` | Metrics TSDB                  |

node-exporter is internal to `observability` only. Host-level listeners
besides SSH are `100.127.233.71:3000` (Grafana), `100.127.233.71:9090`
(Prometheus) and these, which run natively and are not managed by this repo:

- T3 Code (`t3 service install`): `127.0.0.1:3773` and `100.127.233.71:3773`.
  It also runs its own `cloudflared` tunnel (`*.t3coderelay.com`), so it is
  reachable from the internet independently of the ingress stack.
- Plateful connector (user service `plateful-connector`, repo `~/plateful`):
  `100.127.233.71:8787`, bearer token required.

The `whatsgoingon-db-1` Postgres container (also not in this repo) listens on
`127.0.0.1:5432` only.

## Stacks and networks

| Folder         | Compose project | Services                                 | Stateful volumes                                                      |
|----------------|-----------------|------------------------------------------|-----------------------------------------------------------------------|
| `ingress/`        | `ingress`          | `cloudflared`, `traefik`, `docker-socket-proxy` | none (config + `ingress/.env` + certs on disk)                    |
| `portfolio/`      | `portfolio`        | `caddy`                                  | none                                                                  |
| `observability/`  | `observability`    | `grafana`, `prometheus`, `node-exporter` | `observability_grafana_data`, `observability_prometheus_data` (TSDB, 30d retention) |

Each folder is its own Compose project (project name = folder name). The
`ingress` project **creates** the shared user-defined bridge network `edge`;
`portfolio` references it as `external: true` and must come up after it
(`make up` handles the ordering). `observability` is not on `edge` (tailnet-only).

## Operations

- Bring-up / teardown / status: `make up`, `make status`, `make down` from the
  repo root (see `README.md`).
- Image updates: `docs/runbooks/update-images.md`.
- Tunnel token rotation: `docs/runbooks/rotate-tunnel-token.md`.
- Backup and restore: `docs/runbooks/backup-restore-observability.md`.
- Public-repo hygiene: never commit `ingress/.env`, `ingress/certs/*.key`,
  `ingress/certs/*.csr`, or `*.bak-*` (covered by `.gitignore`s).
  `ingress/certs/origin.pem` is a public certificate and is tracked.
