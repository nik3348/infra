SHELL := /bin/bash
STACKS := ingress portfolio observability t3code

.PHONY: up status config down logs

# Bring stacks up in dependency order (ingress creates the shared `edge` network first).
up:
	@for s in $(STACKS); do echo "==> $$s"; docker compose -f $$s/compose.yaml up -d --remove-orphans; done

status:
	@for s in $(STACKS); do echo "==> $$s"; docker compose -f $$s/compose.yaml ps; done

config:
	@for s in $(STACKS); do docker compose -f $$s/compose.yaml config -q && echo "$$s: OK"; done

# Tear down in reverse order so dependants detach from the shared network first.
down:
	@for s in t3code observability portfolio ingress; do echo "==> $$s"; docker compose -f $$s/compose.yaml down; done

logs:
	docker logs -f --tail=100 cloudflared
