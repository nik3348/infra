# Runbook: rotating the Cloudflare Tunnel token

The `cloudflared` connector authenticates with `TUNNEL_TOKEN` in
`/home/ubuntu/infra/ingress/.env` (untracked, mode 600; template is
`.env.example`).

## Rotate

1. In the Cloudflare dashboard: **Networks → Tunnels → select the tunnel →
   Configure**. Refresh/regenerate the token (a refreshed token invalidates
   the previous one immediately). Copy the full token value for
   `TUNNEL_TOKEN`.
2. Edit `/home/ubuntu/infra/ingress/.env` (keep `chmod 600`):

       TUNNEL_TOKEN=<new token>

3. Recreate only cloudflared:

       cd /home/ubuntu/infra/ingress
       docker compose up -d --force-recreate cloudflared

4. Verify:

       docker inspect --format '{{.State.Health.Status}}' cloudflared   # healthy
       docker logs cloudflared --tail 20
       curl -sI https://nicklaijy.com | head -1                        # 200

   The healthcheck (`cloudflared tunnel --metrics 0.0.0.0:20241 ready`)
   proves the tunnel has live Cloudflare connections; the container can look
   "Up" while disconnected, so check health, not just status.

## If it breaks

- `docker logs cloudflared` shows auth errors → token value is wrong/expired;
  paste it again (no quotes, single line) and recreate.
- Rollback: restore the previous token from the Cloudflare dashboard refetch
  (old token is dead after refresh) or from a restic snapshot of
  `/home/ubuntu/infra/ingress/.env`.
