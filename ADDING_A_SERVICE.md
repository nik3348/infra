# Adding a new service behind Traefik

Traefik auto-discovers containers via Docker labels (read-only socket proxy).
To publish a service on a subdomain you ONLY add labels and run
`docker compose up -d` — no Traefik/proxy config file edits.

## Steps

1. Add a container to any `docker-compose.yml` on this host.
2. Attach it to the shared `edge` network (external:true).
3. Add the labels below.
4. Run `docker compose up -d`.

## Minimal copy-paste snippet

```yaml
services:
  myapp:
    image: nginx:alpine            # any image
    networks:
      - edge
    labels:
      traefik.enable: "true"
      traefik.http.routers.myapp.rule: "Host(`myapp.example.com`)"
      traefik.http.routers.myapp.entrypoints: "websecure"
      traefik.http.routers.myapp.tls: "true"
      traefik.http.services.myapp.loadbalancer.server.port: "80"

networks:
  edge:
    external: true
    name: edge
```

Traefik watches the Docker socket and picks up the router automatically.

## DNS / Cloudflare requirement

Traefik routes by Host header, so the subdomain must resolve to the tunnel.
Create ONE wildcard record in Cloudflare (works for any future subdomain):

    Type:  CNAME
    Name:  *
    Target:  <tunnel-uuid>.cfargotunnel.com
    Proxy status:  Proxied (orange cloud)

Replace `<tunnel-uuid>` with the UUID from Cloudflare Zero Trust > Networks >
Tunnels. Keep it orange-cloud so Cloudflare terminates TLS.

Then add an ingress rule per hostname in the tunnel config:

```yaml
ingress:
  - hostname: myapp.example.com
    service: https://localhost:443
    originRequest:
      noTLSVerify: true
  - service: http_status:404
```

(`noTLSVerify` is needed because Traefik's own cert is self-signed — real TLS
lives at Cloudflare.)
