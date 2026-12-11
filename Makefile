# Қысқа командалар. Көмек: make help
SHELL := /bin/bash
.DEFAULT_GOAL := help

help: ## Командалар тізімі
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-12s\033[0m %s\n",$$1,$$2}'

init: ## .env файлын жасау
	@test -f .env || (cp .env.example .env && echo ".env created - change the password!")

up: init ## Жүйені көтеру
	docker compose up -d --build --wait

down: ## Тоқтату (деректер сақталады)
	docker compose down

backup: ## Қазір көшірме жасау
	docker compose exec backup /scripts/backup.sh

restore: ## Соңғы көшірмеден қалпына келтіру (make restore FILE=shopdb_....sql.gz)
	docker compose exec backup /scripts/restore.sh $(or $(FILE),latest)

list: ## Көшірмелер тізімі
	docker compose exec backup ls -lh /backups

status: ## Көшіру күйі (status.json) және контейнер денсаулығы
	@docker compose exec backup cat /backups/status.json
	@docker compose exec backup /scripts/healthcheck.sh || true
	@docker compose ps

logs: ## Журналдар (соңғы 100 жол)
	docker compose logs --tail=100 -f

psql: ## psql консолі
	docker compose exec db sh -c 'psql -U $$POSTGRES_USER -d $$POSTGRES_DB'

check: ## Деректер бүтіндік хэштері
	@./scripts/fingerprint.sh

test: ## Толық авто-тест (көшіру/апат/қалпына келтіру)
	./scripts/test_recovery.sh

demo: ## Қорғауға арналған демо
	./scripts/demo.sh

clean: ## ⚠ Контейнерлер мен volume-ды жою (backups/ қалады)
	docker compose down -v

.PHONY: help init up down backup restore list status logs psql check test demo clean
