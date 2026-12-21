# Adding a new service behind Traefik

Domain is LIVE: `nicklaijy.com`. Public ingress is Cloudflare Tunnel ONLY
(no host ports are published; Cloudflare terminates TLS at the edge).
Traefik auto-discovers containers via Docker labels (read-only socket proxy).
To publish a service on a subdomain you ONLY add labels and run
`docker compose up -d` — no Traefik/proxy config file edits.

## Steps

Each service is a folder in this monorepo with its own `docker-compose.yml`
(see `site/` and `monitoring/`), running as its own Compose project:

1. Create `/home/ubuntu/edge/<service>/docker-compose.yml` (or add a container
   to an existing service stack's compose).
2. Attach it to the shared `edge` network (external:true) — see snippet below.
3. Add the labels below.
4. Run `docker compose up -d` from that folder.

## Minimal copy-paste snippet

```yaml
services:
  myapp:
    image: nginx:alpine            # any image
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

## DNS / Cloudflare (already configured)

DNS already exists, proxied (orange cloud), pointing at the tunnel
`df776f0b-37d3-42f9-989d-45da464173c5`:

    Type: CNAME   Name: nicklaijy.com     Target: df776f0b-37d3-42f9-989d-45da464173c5.cfargotunnel.com
    Type: CNAME   Name: *.nicklaijy.com   Target: df776f0b-37d3-42f9-989d-45da464173c5.cfargotunnel.com

The tunnel ingress (remotely managed in Cloudflare) is ALREADY configured
for both `nicklaijy.com` and `*.nicklaijy.com` -> `https://traefik:443`
(originRequest.noTLSVerify: true), plus a catch-all `http_status:404`.
New subdomains need no Cloudflare changes — just Traefik labels.

The `cloudflared` container (in this stack, on the `edge` network) runs the
tunnel using `TUNNEL_TOKEN` from the untracked `.env`. `noTLSVerify` is set on
that tunnel ingress because Traefik serves a Cloudflare Origin CA certificate
(`certs/origin.pem`, not publicly trusted by browsers); real public TLS is
terminated at Cloudflare. See `README.md` for the full request flow.
