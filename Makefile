SHELL := /bin/bash
STACKS := edge site monitoring

.PHONY: up status config down logs

# Bring stacks up in dependency order (edge creates the shared `edge` network first).
up:
	@for s in $(STACKS); do echo "==> $$s"; docker compose -f $$s/docker-compose.yml up -d --remove-orphans; done

status:
	@for s in $(STACKS); do echo "==> $$s"; docker compose -f $$s/docker-compose.yml ps; done

config:
	@for s in $(STACKS); do docker compose -f $$s/docker-compose.yml config -q && echo "$$s: OK"; done

# Tear down in reverse order so dependants detach from the shared network first.
down:
	@for s in monitoring site edge; do echo "==> $$s"; docker compose -f $$s/docker-compose.yml down; done

logs:
	docker logs -f --tail=100 cloudflared
