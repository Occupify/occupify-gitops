.PHONY: network dns-refresh \
        gateway identity core payment noti administration agentic admin -agentic \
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


clean-all:
	@echo ">> Cleaning all compose services..."
	podman compose -f compose/gateway/compose.prod.yml down 2>/dev/null || true
	podman compose -f compose/identity/compose.prod.yml down 2>/dev/null || true
	podman compose -f compose/core/compose.prod.yml down 2>/dev/null || true
	podman compose -f compose/payment/compose.prod.yml down 2>/dev/null || true
	podman compose -f compose/noti/compose.prod.yml down 2>/dev/null || true
	podman compose -f compose/administration/compose.prod.yml down 2>/dev/null || true
	podman compose -f compose/agentic/compose.prod.yml down 2>/dev/null || true
