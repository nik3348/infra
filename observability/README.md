# observability — observability stack

Compose project `observability`. Grafana + Prometheus + node-exporter for the
box. Public access to Grafana only, at `https://grafana.nicklaijy.com` behind
Cloudflare Access; Prometheus and node-exporter stay internal.

## Services

| Service       | Role                                   | Exposure                        |
|---------------|----------------------------------------|---------------------------------|
| `grafana`     | Dashboards / users / datasources       | Traefik host `grafana.nicklaijy.com` :3000, Cloudflare Access gated |
| `prometheus`  | Metrics TSDB, 30d retention            | host `127.0.0.1:9090` only (not routed) |
| `node-exporter` | Host metrics (`/host` read-only mounts) | internal only (`:9100`)       |

Scrape config: `prometheus.yml` (jobs `prometheus` and `node`, 15s interval).
Grafana env vars (public URL, secure cookies) and Traefik labels live in
`compose.yaml`; `GF_SECURITY_ADMIN_USER=admin` and no password env is
set — the admin password is whatever is stored in Grafana's DB.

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

Check Grafana from outside: `https://grafana.nicklaijy.com` should 302 to
Cloudflare Access. Images are digest-pinned; bumping follows
[docs/runbooks/update-images.md](../docs/runbooks/update-images.md).
