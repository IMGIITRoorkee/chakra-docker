.DEFAULT_GOAL := help

COMPOSE := $(shell if docker compose version >/dev/null 2>&1; then echo "docker compose"; else echo "docker-compose"; fi)
CURRENT_UID := $(shell id -u):$(shell id -g)

.PHONY: help clone env build up down ps logs shell manage

help: ## List available targets
	@awk 'BEGIN {FS = ":.*## "} /^[a-zA-Z0-9_-]+:.*## / {printf "  %-10s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

clone: ## Clone all Chakra repositories into ./codebase
	./scripts/clone.sh

env: ## Write postgres/database.env and rabbitmq/message_broker.env (set FORCE=1 to overwrite)
	@test -n "$(DB_NAME)" || { echo "DB_NAME is required" >&2; exit 1; }
	@test -n "$(DB_USER)" || { echo "DB_USER is required" >&2; exit 1; }
	@test -n "$(DB_PASSWORD)" || { echo "DB_PASSWORD is required" >&2; exit 1; }
	@test -n "$(BROKER_USER)" || { echo "BROKER_USER is required" >&2; exit 1; }
	@test -n "$(BROKER_PASS)" || { echo "BROKER_PASS is required" >&2; exit 1; }
	@if [ -f postgres/database.env ] && [ "$(FORCE)" != "1" ]; then \
		echo "postgres/database.env exists; pass FORCE=1 to overwrite" >&2; exit 1; \
	fi
	@if [ -f rabbitmq/message_broker.env ] && [ "$(FORCE)" != "1" ]; then \
		echo "rabbitmq/message_broker.env exists; pass FORCE=1 to overwrite" >&2; exit 1; \
	fi
	sed -e "s|\[\[db\]\]|$(DB_NAME)|g" -e "s|\[\[user\]\]|$(DB_USER)|g" -e "s|\[\[pass\]\]|$(DB_PASSWORD)|g" \
		postgres/database_stencil.env > postgres/database.env
	sed -e "s|\[\[user\]\]|$(BROKER_USER)|g" -e "s|\[\[pass\]\]|$(BROKER_PASS)|g" \
		rabbitmq/message_broker_stencil.env > rabbitmq/message_broker.env

build: ## Build all service images non-interactively
	./scripts/build/postgres.sh </dev/null
	./scripts/build/rabbitmq.sh </dev/null
	./scripts/build/memcached.sh </dev/null
	./scripts/build/core.sh </dev/null
	./scripts/build/django.sh </dev/null
	./scripts/build/next.sh </dev/null

up: ## Start the full stack and wait for healthy containers
	CURRENT_UID=$(CURRENT_UID) $(COMPOSE) --profile core up -d --wait

down: ## Stop and remove the stack containers
	$(COMPOSE) --profile core down

ps: ## Show stack container status
	$(COMPOSE) --profile core ps

logs: ## Follow container logs (optional: S=<service>)
	$(COMPOSE) --profile core logs -f $(S)

shell: ## Open a bash shell in chakra-backend with .env sourced
	$(COMPOSE) exec chakra-backend bash -c "source chakra_backend/.env && exec bash"

manage: ## Run a Django management command (e.g. CMD="migrate")
	@test -n "$(CMD)" || { echo "CMD is required (e.g. make manage CMD=\"migrate\")" >&2; exit 1; }
	$(COMPOSE) exec chakra-backend bash -c 'source chakra_backend/.env && exec python3 manage.py $(CMD)'
