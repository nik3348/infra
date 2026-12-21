# Adding a new service behind Traefik

Public ingress is Cloudflare Tunnel ONLY (no host ports are published;
Cloudflare terminates TLS at the edge). Traefik auto-discovers containers via
Docker labels (read through `docker-socket-proxy`), so publishing a service on
a subdomain only needs labels — no Traefik/proxy config edits.

DNS and tunnel ingress are already configured for `nicklaijy.com` and
`*.nicklaijy.com` → `https://traefik:443`; see
[docs/architecture.md](../docs/architecture.md#dns-and-cloudflare-tunnel).
New subdomains need no Cloudflare changes — just Traefik labels.

## Steps

Each service is a folder in this monorepo with its own `docker-compose.yml`
(see `site/` and `monitoring/`), running as its own Compose project:

1. Create `/home/ubuntu/infra/<service>/docker-compose.yml` (or add a container
   to an existing service stack's compose).
2. Attach it to the shared `edge` network (external:true) — see snippet below.
3. Add the labels below.
4. Run `docker compose up -d` from that folder.

## Minimal copy-paste snippet

```yaml
services:
  myapp:
    image: nginx:alpine            # any image (pin digest like the other stacks)
    networks:
      - edge
    labels:
      traefik.enable: "true"
      traefik.http.routers.myapp.rule: "Host(`myapp.nicklaijy.com`)"
      traefik.http.routers.myapp.entrypoints: "websecure"
      traefik.http.routers.myapp.tls: "true"
      traefik.http.services.myapp.loadbalancer.server.port: "80"

networks:
  edge:
    external: true
    name: edge
```
Traefik watches the Docker socket and picks up the router automatically.

`cloudflared` (this stack, on the `edge` network) runs the tunnel using
`TUNNEL_TOKEN` from the untracked `.env`; `noTLSVerify` is set on the tunnel
ingress because Traefik serves a Cloudflare Origin CA cert
(`certs/origin.pem`, not publicly trusted by browsers).
