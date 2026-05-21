name: Makefile for Vault Secret Boilerplate
shell: /bin/bash

.PHONY: help setup local-up local-down test clean deploy audit docs

help: ## Show this help menu
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-20s\033[0m %s\n", $$1, $$2}'

setup: ## Setup project (make scripts executable)
	chmod +x scripts/*.sh
	chmod +x kubernetes/deploy.sh
	@echo "✅ Project setup complete"

local-up: ## Start local Vault and PostgreSQL
	docker-compose up -d
	@echo "⏳ Waiting for services..."
	sleep 5
	curl http://localhost:8200/v1/sys/health | jq '.' || true
	@echo "✅ Services running (Vault: http://localhost:8200)"

local-down: ## Stop local services
	docker-compose down

local-logs: ## Show local service logs
	docker-compose logs -f

init-vault: ## Initialize Vault with configuration
	@echo "🔐 Initializing Vault..."
	scripts/init-vault.sh

test-rotation: ## Test credential rotation
	@echo "🧪 Testing credential rotation..."
	scripts/test-rotation.sh

audit: ## Show credential audit report
	@echo "🔍 Running credential audit..."
	scripts/audit-credentials.sh

tf-plan: ## Terraform plan
	cd terraform && terraform plan

tf-apply: ## Terraform apply
	cd terraform && terraform apply

tf-destroy: ## Terraform destroy (careful!)
	cd terraform && terraform destroy

tf-init: ## Terraform init
	cd terraform && terraform init

k8s-deploy: ## Deploy to Kubernetes
	@echo "🚀 Deploying to Kubernetes..."
	cd kubernetes && ./deploy.sh

k8s-status: ## Show Kubernetes deployment status
	@echo "📊 Deployment status:"
	kubectl get pods -n production
	kubectl get secrets -n production
	kubectl get externalsecrets -n production

k8s-logs: ## Show application logs
	kubectl logs -l app=app -n production -f

clean: local-down ## Clean everything (local services + Terraform)
	rm -rf .terraform
	rm -rf terraform/.terraform
	rm -rf terraform/*.tfstate*
	@echo "✅ Cleanup complete"

docs: ## Generate docs
	@echo "📚 Documentation:"
	@echo "  • Getting Started: docs/GETTING_STARTED.md"
	@echo "  • Architecture: docs/ARCHITECTURE.md"
	@echo "  • README: README.md"

.DEFAULT_GOAL := help

# Development targets
.PHONY: dev
dev: local-up init-vault audit ## Start local development environment with Vault

.PHONY: test-all
test-all: test-rotation audit ## Run all tests

.PHONY: prod-deploy
prod-deploy: tf-plan tf-apply k8s-deploy ## Deploy to production (caution: requires approval)

.PHONY: prod-destroy
prod-destroy: ## Destroy production infrastructure (caution!)
	@echo "⚠️  WARNING: This will destroy production infrastructure"
	@echo "Press Ctrl+C to cancel, or wait 10 seconds to continue"
	sleep 10
	$(MAKE) tf-destroy
	$(MAKE) k8s-destroy
