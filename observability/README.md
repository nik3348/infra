# observability — observability stack

Compose project `observability`. Grafana + Prometheus + node-exporter for the
box. **Tailnet-only**: Grafana and Prometheus are published only on this node's
Tailscale IPv4 (`100.127.233.71`, `flagship`), reachable from tailnet devices
over WireGuard — not via Cloudflare Tunnel/Access, the public host IP, or
Traefik. node-exporter stays internal.

## Access (Tailscale)

From any device joined to the tailnet (MagicDNS on):

- Grafana: `http://flagship.tail6d0584.ts.net:3000`
- Prometheus: `http://flagship.tail6d0584.ts.net:9090`

Plain HTTP, but only inside the encrypted WireGuard tunnel; Grafana's own
login still applies. The ports are bound to the Tailscale IP only
(`100.127.233.71:3000` / `:9090` in `compose.yaml`), so they are unreachable
via `213.35.110.198` or `grafana.nicklaijy.com`. If the node is re-enrolled in
Tailscale and gets a new IPv4, update those binds (and
`GF_SERVER_ROOT_URL`) to match `tailscale ip -4`.

## Services

| Service       | Role                                   | Exposure                        |
|---------------|----------------------------------------|---------------------------------|
| `grafana`     | Dashboards / users / datasources       | tailnet `flagship.tail6d0584.ts.net:3000` only |
| `prometheus`  | Metrics TSDB, 30d retention            | tailnet `flagship.tail6d0584.ts.net:9090` only |
| `node-exporter` | Host metrics (`/host` read-only mounts) | internal only (`:9100`)       |

Scrape config: `prometheus.yml` (jobs `prometheus` and `node`, 15s interval).
Grafana env vars (tailnet root URL, cookies) live in `compose.yaml`;
`GF_SECURITY_ADMIN_USER=admin` and no password env is set — the admin password
is whatever is stored in Grafana's DB.

## State

Persistent volumes (created by Compose):

- `observability_grafana_data` — `grafana.db` (dashboards, users, datasources,
  plugins) at `/var/lib/grafana`
- `observability_prometheus_data` — TSDB blocks at `/prometheus`

Both are backed up nightly by the `server-backup` cron (03:30 UTC, restic to
Cloudflare R2; script `~/.hermes/scripts/backup.sh`, retention 7 daily /
4 weekly / 6 monthly). Restore procedure:
[docs/runbooks/backup-restore-observability.md](../docs/runbooks/backup-restore-observability.md).

## Operations

    cd /home/ubuntu/infra && make up
    cd /home/ubuntu/infra/observability && docker compose ps
    docker logs grafana | tail
    docker exec prometheus wget -qO- 'http://localhost:9090/api/v1/targets?state=active'

Check Grafana from the tailnet: `curl http://100.127.233.71:3000/api/health`
returns `database: ok` (and Prometheus:
`curl http://100.127.233.71:9090/-/healthy`). The old
`https://grafana.nicklaijy.com` route no longer reaches Grafana — Traefik has
no router for it (it 404s at the origin; the Cloudflare Access application
for that hostname was deleted via the Cloudflare API MCP). Images are
digest-pinned; bumping follows
[docs/runbooks/update-images.md](../docs/runbooks/update-images.md).
