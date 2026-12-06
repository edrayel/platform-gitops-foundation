SHELL := /usr/bin/bash
.DEFAULT_GOAL := help

CLUSTER_NAME := vcp1
KIND_CONFIG := k8s/kind/cluster.yaml
KUBECTL := kubectl --context kind-$(CLUSTER_NAME)

.PHONY: help status cluster-up cluster-down cluster-status
help: ## Show available targets
	@awk 'BEGIN {FS = ":.*##"; printf "Targets:\n"} /^[a-zA-Z0-9_.-]+:.*##/ {printf "  %-22s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

status: ## Show local tool versions (missing tools are reported)
	@for t in docker go kubectl kind terraform helm argocd vcluster gh; do \
		if command -v $$t >/dev/null 2>&1; then printf "%-10s %s\n" "$$t" "$$(command -v $$t)"; else printf "%-10s MISSING\n" "$$t"; fi; \
	done

cluster-up: ## Create local kind cluster (vcp1)
	kind get clusters | grep -qx '$(CLUSTER_NAME)' || kind create cluster --name $(CLUSTER_NAME) --config $(KIND_CONFIG)
	$(KUBECTL) cluster-info
	$(KUBECTL) get nodes -o wide

cluster-status: ## Show cluster and node status
	$(KUBECTL) cluster-info
	$(KUBECTL) get nodes -o wide
	$(KUBECTL) get ns

cluster-down: ## Delete local kind cluster (vcp1)
	kind delete cluster --name $(CLUSTER_NAME)

TF_DIR := terraform/local-platform

.PHONY: tf-fmt tf-init tf-validate tf-plan tf-apply tf-destroy
tf-fmt: ## Format Terraform
	terraform -chdir=$(TF_DIR) fmt -recursive

tf-init: ## Init Terraform
	terraform -chdir=$(TF_DIR) init

tf-validate: ## Validate Terraform
	terraform -chdir=$(TF_DIR) validate

tf-plan: ## Terraform plan (local kind)
	terraform -chdir=$(TF_DIR) plan

tf-apply: ## Terraform apply (local kind)
	terraform -chdir=$(TF_DIR) apply -auto-approve

tf-destroy: ## Terraform destroy (local kind)
	terraform -chdir=$(TF_DIR) destroy -auto-approve

SERVICE_DIR := services/agent-platform
IMAGE := local/agent-platform:dev

.PHONY: svc-test svc-vet svc-build svc-docker-build
svc-test: ## Run Go service tests
	$(MAKE) -C $(SERVICE_DIR) test

svc-vet: ## Run Go vet
	$(MAKE) -C $(SERVICE_DIR) vet

svc-build: ## Build Go service binary
	$(MAKE) -C $(SERVICE_DIR) build

svc-docker-build: ## Build service Docker image
	$(MAKE) -C $(SERVICE_DIR) docker-build IMAGE=$(IMAGE)

.PHONY: argocd-install argocd-status argocd-password
argocd-install: ## Install Argo CD (Helm, minimal values) into kind-vcp1
	kubectl --context kind-$(CLUSTER_NAME) create namespace argocd --dry-run=client -o yaml | kubectl --context kind-$(CLUSTER_NAME) apply -f -
	helm repo add argo https://argoproj.github.io/argo-helm >/dev/null 2>&1 || true
	helm repo update argo
	helm --kube-context kind-$(CLUSTER_NAME) upgrade --install argocd argo/argo-cd --namespace argocd --version 10.20.4 -f argocd/values.yaml --wait --timeout 300s

argocd-status: ## Show Argo CD pods/apps
	$(KUBECTL) -n argocd get pods,svc
	$(KUBECTL) -n argocd get applications.argoproj.io 2>/dev/null || true

argocd-password: ## Print initial Argo CD admin password
	$(KUBECTL) -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo

.PHONY: rbac-check backup-drill
rbac-check: ## Run RBAC least-privilege can-i drill
	bash scripts/rbac-check.sh

backup-drill: ## Export namespace resources and validate restore with --dry-run=server
	bash scripts/backup-drill.sh
