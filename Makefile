SUDO_PODMAN_COMPOSE ?= sudo podman compose
JOB_FINDER_TAG ?= latest

.PHONY: network dns-refresh \
        gateway identity core payment noti administration agentic admin -agentic \
        job-finder stop-job-finder job-finder-crawl-now job-finder-logs job-finder-health \
        stop-gateway stop-identity stop-core stop-payment stop-noti stop-administration stop-agentic stop-admin stop-be-agentic \
        clean-all

network:
	@podman network exists occupify-network || podman network create occupify-network

dns-refresh:
	@echo ">> Refreshing Aardvark DNS daemon..."
	@pkill -u "$$(id -u)" aardvark-dns || true

gateway:
	@echo ">> Pulling occupify-gateway image..."
	podman pull ghcr.io/occupify/occupify-gateway:latest
	@echo ">> Starting Gateway service..."
	podman compose -f compose/gateway/compose.prod.yml up -d

identity:
	@echo ">> Pulling occupify-identity image..."
	podman pull ghcr.io/occupify/occupify-identity:latest
	@echo ">> Starting Identity service + Postgres..."
	podman compose -f compose/identity/compose.prod.yml up -d

core:
	@echo ">> Pulling occupify-core image..."
	podman pull ghcr.io/occupify/occupify-core:latest
	@echo ">> Starting Core service + Postgres..."
	podman compose -f compose/core/compose.prod.yml up -d

payment:
		@echo ">> Pulling occupify-payment image..."
	podman pull ghcr.io/occupify/occupify-payment:latest
	@echo ">> Starting Payment service + Postgres..."
	podman compose -f compose/payment/compose.prod.yml up -d

noti:
	@echo ">> Pulling occupify-noti image..."
	podman pull ghcr.io/occupify/occupify-noti:latest
	@echo ">> Starting Noti service + Postgres..."
	podman compose -f compose/noti/compose.prod.yml up -d

be-agentic: network dns-refresh
	@echo ">> Pulling occupify-agentic image..."
	podman pull ghcr.io/occupify/occupify-agentic:latest
	systemctl --user daemon-reload
	systemctl --user restart occupify-be-agentic
	@sleep 3
	@podman ps | grep occupify-agentic || true
	@podman ps | grep occupify-cv-compiler || true

administration:
	@echo ">> Pulling occupify-administration image..."
	podman pull ghcr.io/occupify/occupify-administration:latest
	@echo ">> Starting Administration service + Postgres..."
	podman compose -f compose/administration/compose.prod.yml up -d


job-finder:
	@if [ ! -f env/job-finder.env ]; then \
		echo "ERROR: env/job-finder.env not found. Copy env/job-finder.env.example to env/job-finder.env and configure secrets first." >&2; \
		exit 1; \
	fi
	@echo ">> Configuring host Nginx reverse proxy (-> 127.0.0.1:8000)..."
	sudo cp nginx/job-finder.conf /etc/nginx/sites-available/job-finder
	sudo ln -sf /etc/nginx/sites-available/job-finder /etc/nginx/sites-enabled/job-finder
	sudo rm -f /etc/nginx/sites-enabled/default
	sudo nginx -t
	sudo systemctl reload-or-restart nginx
	@echo ">> Pulling occupify-se363-job-finder:$(JOB_FINDER_TAG) images..."
	sudo JOB_FINDER_TAG=$(JOB_FINDER_TAG) podman compose -f compose/job-finder/compose.prod.yml pull job-finder-api job-finder-crawler
	@echo ">> Starting Job Finder stack (Postgres, Redis, API, Crawler)..."
	sudo JOB_FINDER_TAG=$(JOB_FINDER_TAG) podman compose -f compose/job-finder/compose.prod.yml up -d --force-recreate

stop-job-finder:
	@echo ">> Stopping Job Finder stack..."
	$(SUDO_PODMAN_COMPOSE) -f compose/job-finder/compose.prod.yml down

job-finder-crawl-now:
	@if [ ! -f env/job-finder.env ]; then \
		echo "ERROR: env/job-finder.env not found. Copy env/job-finder.env.example to env/job-finder.env and configure secrets first." >&2; \
		exit 1; \
	fi
	@echo ">> Running one-shot full-page Job Finder crawl..."
	sudo JOB_FINDER_TAG=$(JOB_FINDER_TAG) podman compose -f compose/job-finder/compose.prod.yml run --rm job-finder-crawler python crawler/run_crawler.py crawl --source all --max-age-days 30

job-finder-logs:
	$(SUDO_PODMAN_COMPOSE) -f compose/job-finder/compose.prod.yml logs -f --tail=100 job-finder-api job-finder-crawler

job-finder-health:
	@echo ">> Checking Nginx health..."
	curl -sf http://127.0.0.1/nginx-health
	@echo ">> Checking Job Finder API health via Nginx..."
	curl -sf http://127.0.0.1/health && echo ""
	@echo ">> Job Finder containers:"
	sudo podman ps --filter name=occupify-job-finder


clean-all:
	@echo ">> Cleaning all compose services..."
	podman compose -f compose/gateway/compose.prod.yml down 2>/dev/null || true
	podman compose -f compose/identity/compose.prod.yml down 2>/dev/null || true
	podman compose -f compose/core/compose.prod.yml down 2>/dev/null || true
	podman compose -f compose/payment/compose.prod.yml down 2>/dev/null || true
	podman compose -f compose/noti/compose.prod.yml down 2>/dev/null || true
	podman compose -f compose/administration/compose.prod.yml down 2>/dev/null || true
	podman compose -f compose/agentic/compose.prod.yml down 2>/dev/null || true
	$(SUDO_PODMAN_COMPOSE) -f compose/job-finder/compose.prod.yml down 2>/dev/null || true
