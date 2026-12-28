# Runbook: updating digest-pinned images

External images in the stacks are pinned by `@sha256:...` digest (with a
comment saying "update deliberately"). A plain `docker compose pull` will not
moves a digest pin — you must look up the new digest and edit the compose file.

## Procedure (per service)

1. Pull the tag you want and read its repo digest:

       docker pull traefik:v3.6
       docker inspect --format '{{index .RepoDigests 0}}' traefik:v3.6
       # -> traefik@sha256:<new>

2. Edit the matching `image:` line in the stack's `compose.yaml`
   (`ingress/`, `portfolio/`, or `observability/`) to the new digest.

3. Recreate just that service and check it:

       cd /home/ubuntu/infra/<stack>
       docker compose up -d --force-recreate <service>
       docker compose ps
       docker logs <container> | tail

   For ingress changes (`traefik`, `cloudflared`) also verify public service:
   `curl -sI https://nicklaijy.com | head -1` (expect 200). Traefik routers:
   `docker exec traefik wget -qO- http://127.0.0.1:8080/api/http/routers`.
   For observability changes verify on the tailnet instead:
   `curl -s http://100.127.233.71:3000/api/health` (expect `database: ok`)
   and `curl -s http://100.127.233.71:9090/-/healthy`.

4. Commit the compose bump and push (`git -C /home/ubuntu/infra commit`,
   `git push`).

## Rollback

Revert the compose change and re-run `docker compose up -d --force-recreate
<service>`, or `git revert` the bump commit and `make up`.

## Notes

- Bump one service at a time; `cloudflared`/`traefik`/`caddy` cause a brief
  ingress blip when recreated.
- After a major Grafana upgrade, check dashboards in the UI and the volume
  `observability_grafana_data` still holds the DB (see
  `backup-restore-observability.md` if a restore is needed).
