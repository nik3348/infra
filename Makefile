SHELL := /bin/bash
STACKS := ingress portfolio observability t3code

.PHONY: up build status config down logs

# Build the locally defined t3code image first (no-op when cached/unchanged),
# then bring stacks up in dependency order (ingress creates the shared `edge` network first).
up:
	@docker compose -f t3code/compose.yaml build
	@for s in $(STACKS); do echo "==> $$s"; docker compose -f $$s/compose.yaml up -d --remove-orphans; done

build:
	docker compose -f t3code/compose.yaml build

status:
	@for s in $(STACKS); do echo "==> $$s"; docker compose -f $$s/compose.yaml ps; done

config:
	@for s in $(STACKS); do docker compose -f $$s/compose.yaml config -q && echo "$$s: OK"; done

# Tear down in reverse order so dependants detach from the shared network first.
down:
	@for s in t3code observability portfolio ingress; do echo "==> $$s"; docker compose -f $$s/compose.yaml down; done

logs:
	docker logs -f --tail=100 cloudflared
