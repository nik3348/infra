# nicklaijy.com — infrastructure monorepo

Configuration for the Oracle Cloud box serving `nicklaijy.com`: Cloudflare
Tunnel → Traefik → per-service Compose stacks. (This repository is currently
hosted at `github.com/nik3348/monitoring`; the repo is public — see hygiene
notes below.)

## Layout

```
/home/ubuntu/infra/
├── README.md                     # you are here
├── Makefile                      # make up / status / config / down / logs
├── docs/
│   ├── architecture.md           # request flow, DNS, tunnel, routing, stacks
│   └── runbooks/
│       ├── update-images.md      # bumping digest-pinned images
│       ├── rotate-tunnel-token.md
│       └── backup-restore-monitoring.md
├── edge/                         # ingress stack (project `edge`)
│   ├── docker-compose.yml        # traefik, cloudflared, docker-socket-proxy
│   ├── traefik.yml
│   ├── dynamic/middlewares.yml
│   ├── certs/                    # origin.pem tracked; origin.key/.csr ignored
│   ├── .env                      # TUNNEL_TOKEN — untracked, mode 600
│   ├── .env.example
│   ├── README.md
│   └── ADDING_A_SERVICE.md       # how to expose a new service on a subdomain
├── site/                         # apex static site stack (project `site`)
│   ├── docker-compose.yml        # caddy
│   ├── Caddyfile
│   ├── html/index.html
│   └── README.md
└── monitoring/                   # observability stack (project `monitoring`)
    ├── docker-compose.yml        # grafana, prometheus, node-exporter
    ├── prometheus.yml
    ├── .gitignore
    └── README.md
```

Each folder is an independent Compose project. `edge/` creates the shared
`edge` network and must be up first; `site/` and `monitoring/` attach to it
as `external: true`.

## Quick start

Run from the repo root (order is encoded in the Makefile):

    make up        # edge (ingress) first, then site, monitoring
    make status    # compose ps for each stack
    make config    # validate all compose files
    make down      # reverse order: monitoring, site, edge
    make logs      # follow cloudflared logs (tunnel health)

## Docs

- [docs/architecture.md](docs/architecture.md) — request flow diagram, DNS +
  tunnel details, routes, stacks, networks.
- [edge/README.md](edge/README.md) — ingress stack internals and rebuild steps.
- [edge/ADDING_A_SERVICE.md](edge/ADDING_A_SERVICE.md) — publish a new service
  via Traefik labels.
- [site/README.md](site/README.md), [monitoring/README.md](monitoring/README.md)
  — per-stack notes, access, state, operations.
- Runbooks: [update-images](docs/runbooks/update-images.md),
  [rotate-tunnel-token](docs/runbooks/rotate-tunnel-token.md),
  [backup-restore-monitoring](docs/runbooks/backup-restore-monitoring.md).

## Public-repo hygiene

This repository is public. Never commit:

- `edge/.env` (Cloudflare tunnel token)
- `edge/certs/*.key`, `edge/certs/*.csr` (Origin CA private key / CSR)
- `*.bak-*`

All are covered by `.gitignore`s. `edge/certs/origin.pem` is a public
certificate and is safe to track.
