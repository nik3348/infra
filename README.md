# nicklaijy.com — infrastructure monorepo

Configuration for the Oracle Cloud box serving `nicklaijy.com`: Cloudflare
Tunnel → Traefik → per-service Compose stacks. (This repository is currently
hosted at `github.com/nik3348/monitoring`; the repo is public — see hygiene
notes below.)

## Layout

```
/home/ubuntu/infra/
├── README.md                        # you are here
├── Makefile                         # make up / status / config / down / logs
├── docs/
│   ├── architecture.md              # request flow, DNS, tunnel, routing, stacks
│   └── runbooks/
│       ├── update-images.md         # bumping digest-pinned images
│       ├── rotate-tunnel-token.md
│       └── backup-restore-observability.md
├── ingress/                         # ingress stack (project `ingress`)
│   ├── compose.yaml                 # traefik, cloudflared, docker-socket-proxy
│   ├── traefik.yml
│   ├── dynamic/middlewares.yml
│   ├── certs/                       # origin.pem tracked; origin.key ignored
│   ├── .env                         # TUNNEL_TOKEN — untracked, mode 600
│   ├── .env.example
│   ├── README.md
│   └── ADDING_A_SERVICE.md          # how to expose a new service on a subdomain
├── portfolio/                       # static site stack (project `portfolio`)
│   ├── compose.yaml                 # caddy
│   ├── Caddyfile
│   ├── html/index.html
│   └── README.md
├── observability/                   # observability stack (project `observability`)
│   ├── compose.yaml                 # grafana, prometheus, node-exporter
│   ├── prometheus.yml
│   ├── .gitignore
│   └── README.md
└── t3code/                          # T3 Code coding-agent server (project `t3code`)
    ├── Dockerfile                   # node base + pinned t3; providers bootstrap to /data/.local
    ├── compose.yaml                 # build + loopback port, T3 Connect access
    ├── docker-entrypoint.sh         # volume prep, launcher, provider bootstrap
    ├── install-claude-code          # background Claude Code installer
    ├── t3-pairing-link              # pairing-link helper
    └── README.md
```

Each folder is an independent Compose project. `ingress/` creates the shared
`edge` network (named by role — the perimeter network — not by project) and
must be up first; `portfolio/` and `observability/` attach to it as
`external: true`.

## Quick start

Run from the repo root (order is encoded in the Makefile):

    make build     # build the local t3code image (also done by make up)
    make up        # build t3code, then ingress first, then portfolio, observability, t3code
    make status    # compose ps for each stack
    make config    # validate all compose files
    make down      # reverse order: t3code, observability, portfolio, ingress
    make logs      # follow cloudflared logs (tunnel health)

## Docs

- [docs/architecture.md](docs/architecture.md) — request flow diagram, DNS +
  tunnel details, routes, stacks, networks.
- [ingress/README.md](ingress/README.md) — ingress stack internals and rebuild steps.
- [ingress/ADDING_A_SERVICE.md](ingress/ADDING_A_SERVICE.md) — publish a new service
  via Traefik labels.
- [portfolio/README.md](portfolio/README.md), [observability/README.md](observability/README.md)
  — per-stack notes, access, state, operations.
- [t3code/README.md](t3code/README.md) — T3 Code server, T3 Connect pairing, agents, data.
- Runbooks: [update-images](docs/runbooks/update-images.md),
  [rotate-tunnel-token](docs/runbooks/rotate-tunnel-token.md),
  [backup-restore-observability](docs/runbooks/backup-restore-observability.md).

## Public-repo hygiene

This repository is public. Never commit:

- `ingress/.env` (Cloudflare tunnel token)
- `ingress/certs/*.key`, `ingress/certs/*.csr` (Origin CA private key / CSR)
- `*.bak-*`

All are covered by `.gitignore`s. `ingress/certs/origin.pem` is a public
certificate and is safe to track.
