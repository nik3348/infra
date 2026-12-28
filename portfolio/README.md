# portfolio — apex static site

Compose project `portfolio`. Serves the Astro portfolio at
`https://nicklaijy.com` via Caddy, routed by Traefik in the `ingress` stack.
Source: <https://github.com/nik3348/nik3348.github.io>.

## Files

- `compose.yaml` — `caddy` service on the external `edge` network with
  Traefik labels for `Host(nicklaijy.com)` → `caddy:80` +
  `security-headers@file`, and container name `caddy`. The site and its
  Caddyfile are baked into the image.
- `Caddyfile`, `html/index.html` — the old placeholder, no longer mounted.

## Editing content

Edit the source repo and push to `main`; CI publishes a new image. Then update
`image:` in `compose.yaml` and run:

    cd /home/ubuntu/infra/portfolio
    docker compose up -d caddy

## Operations

    cd /home/ubuntu/infra && make up       # brings ingress → portfolio → observability
    cd /home/ubuntu/infra/portfolio && docker compose ps
    curl -sI https://nicklaijy.com | head -1

No persistent state or volumes. Image is digest-pinned; bumping follows
[docs/runbooks/update-images.md](../docs/runbooks/update-images.md).
