# portfolio — apex static site

Compose project `portfolio`. Serves the static placeholder page for
`https://nicklaijy.com` via Caddy, routed by Traefik in the `ingress` stack.

## Files

- `compose.yaml` — `caddy` service on the external `edge` network with
  Traefik labels for `Host(nicklaijy.com)` → `caddy:80` +
  `security-headers@file`, and container name `caddy`.
- `Caddyfile` — `:80 { root * /srv; file_server }`.
- `html/index.html` — page content; mounted read-only at `/srv`.

## Editing content

Edit `html/index.html`; the directory is bind-mounted, so changes go live
immediately (no restart needed). For structural changes to `Caddyfile`, restart
the container:

    cd /home/ubuntu/infra/portfolio
    docker compose up -d --force-recreate caddy

## Operations

    cd /home/ubuntu/infra && make up       # brings ingress → portfolio → observability
    cd /home/ubuntu/infra/portfolio && docker compose ps
    curl -sI https://nicklaijy.com | head -1

No persistent state or volumes. Image is digest-pinned; bumping follows
[docs/runbooks/update-images.md](../docs/runbooks/update-images.md).
