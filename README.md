# edge — infrastructure monorepo for nicklaijy.com

Monorepo for the Oracle box's public infra. The root is the **shared ingress
stack** (`edge`); each subfolder is an independent service stack that joins
the shared `edge` Docker network and gets routed by Traefik labels.

```
/home/ubuntu/edge/
├── docker-compose.yml      # ingress: traefik, cloudflared, docker-socket-proxy (project `edge`)
├── traefik.yml             # Traefik static config (entrypoints, dashboard, ping)
├── dynamic/middlewares.yml # file-provider middlewares (security headers) + Origin CA cert
├── certs/                  # origin.pem tracked; origin.key/.csr gitignored
├── .env                    # TUNNEL_TOKEN — untracked, mode 600
├── README.md
├── ADDING_A_SERVICE.md
├── site/                   # static apex site stack (project `site`)
│   ├── docker-compose.yml  # caddy
│   ├── Caddyfile
│   └── index.html
└── monitoring/             # observability stack (project `monitoring`)
    ├── docker-compose.yml  # grafana, prometheus, node-exporter
    └── prometheus.yml
```

Each subfolder has its own `docker-compose.yml` and is brought up
independently (`docker compose up -d` from that folder). The root `edge`
stack must be up first because it **creates the `edge` network** that the
service stacks reference as `external: true`.

## Request flow

```
Browser / client
      │  HTTPS (TLS terminates at Cloudflare)
      ▼
Cloudflare edge  ──►  Cloudflare Tunnel (id df776f0b-37d3-42f9-989d-45da464173c5)
                              │  outbound-only connection from cloudflared
                              ▼
                      cloudflared (project `edge`, TUNNEL_TOKEN from .env)
                              │  https://traefik:443  (noTLSVerify; Origin CA cert)
                              ▼
                          traefik (project `edge`, :443 / :80)
                              │  Docker provider reads container labels via
                              │  docker-socket-proxy (read-only socket)
              ┌───────────────┼────────────────────────┐
              ▼               ▼                        ▼
      site/ caddy      monitoring/ grafana         future stacks
      /srv → :80       :3000                       edge/<svc>/docker-compose.yml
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

| Host                    | Container | Port | Stack         | Notes                                                       |
|-------------------------|-----------|------|---------------|-------------------------------------------------------------|
| `nicklaijy.com`         | caddy     | 80   | `site`        | Static placeholder site (`site/index.html`), `security-headers@file` |
| `grafana.nicklaijy.com` | grafana   | 3000 | `monitoring`  | Gated behind Cloudflare Access                              |

Prometheus and node-exporter are internal to `monitoring` only (Prometheus
bound to `127.0.0.1:9090`; not routed through Traefik).

## Stacks

| Folder        | Compose project | Services                                                    | Host ports |
|---------------|-----------------|-------------------------------------------------------------|------------|
| `.` (root)    | `edge`          | `cloudflared`, `traefik`, `docker-socket-proxy`             | none       |
| `site/`       | `site`          | `caddy`                                                     | none       |
| `monitoring/` | `monitoring`    | `grafana`, `prometheus`, `node-exporter`                    | prometheus `127.0.0.1:9090` |

No other host ports are published. Everything sits on the shared user-defined
bridge network `edge` (created by the root stack). Monitoring volumes are
`monitoring_grafana_data` and `monitoring_prometheus_data`.

## Bring-up order

    cd /home/ubuntu/edge && docker compose up -d
    cd /home/ubuntu/edge/site && docker compose up -d
    cd /home/ubuntu/edge/monitoring && docker compose up -d

Check:

    docker compose ps                        # in each folder
    docker logs cloudflared | tail           # tunnel readiness
    docker exec traefik wget -qO- http://127.0.0.1:8080/api/http/routers

Adding a service: follow `ADDING_A_SERVICE.md`.

## Public-repo hygiene

This repo is public. Never commit `.env` (tunnel token), `certs/*.key`
(Origin CA private key), `certs/*.csr`, or `*.bak-*` — all covered by
`.gitignore`. `certs/origin.pem` is a public certificate and is safe to track.
