# Runbook: backup and restore (observability state + config)

## What is backed up, and how

A nightly T3 Code scheduled task (03:30 UTC) runs
`hedgy run -- ~/hedgy/scripts/backup.sh`: restic to a Cloudflare R2 bucket
(`server-backups`), credentials in `~/.restic-env` (mode 600, not in repo).
Retention: 7 daily, 4 weekly, 6 monthly.

Included:

- `/home/ubuntu/infra` (compose files, configs, certs, `ingress/.env`) —
  `.git` and `*.bak-*` excluded.
- Grafana DB: live copy of `observability_grafana_data/_data/grafana.db`
  (SQLite WAL; low-write service, copy is close to consistent).
- Prometheus TSDB: `observability_prometheus_data/_data` copied after briefly
  stopping/restarting `prometheus` so the WAL is checkpointed.

Stateful volumes live under `/var/lib/docker/volumes/`:
`observability_grafana_data`, `observability_prometheus_data`.

## Manual backup check

    restic snapshots --tag nightly | tail
    sudo ls /var/lib/docker/volumes/observability_grafana_data/_data/grafana.db

## Restore — config files

    restic restore latest --target /tmp/restore \
      --include /home/ubuntu/infra/ingress/.env \
      --include /home/ubuntu/infra/ingress/certs/origin.key
    # review, then copy into place with correct modes/ownership
    sudo cp /tmp/restore/home/ubuntu/infra/ingress/.env /home/ubuntu/infra/ingress/.env
    sudo chmod 600 /home/ubuntu/infra/ingress/.env

For the whole repo: `restic restore latest --target /` (or to a temp dir and
diff/merge), then `git -C /home/ubuntu/infra status` to see drift.

## Restore — Grafana DB

    cd /home/ubuntu/infra/observability && docker compose down
    docker run --rm -v observability_grafana_data:/v \
      -v /tmp/restore/grafana:/from:ro caddy:2-alpine \
      sh -c 'rm -rf /v/* && cp -a /from/. /v/'
    cd /home/ubuntu/infra && make up

(Stop the stack so Grafana is not writing while the DB is replaced.)

## Restore — Prometheus TSDB

    cd /home/ubuntu/infra/observability && docker compose down
    docker run --rm -v observability_prometheus_data:/v \
      -v /tmp/restore/prometheus:/from:ro caddy:2-alpine \
      sh -c 'rm -rf /v/* && cp -a /from/. /v/'
    cd /home/ubuntu/infra && make up

Verify afterwards: `docker compose ps` all healthy, Prometheus targets `up`
(`docker exec prometheus wget -qO- 'http://localhost:9090/api/v1/targets?state=active'`),
Grafana answers on the tailnet (`curl http://100.127.233.71:3000/api/health`),
apex returns 200.
