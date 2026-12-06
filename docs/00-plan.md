# PoC 1 Plan — Platform / GitOps Foundation

## Objective
Produce a local, reproducible Kubernetes platform slice that maps directly to vCluster Labs JD requirements (K8s admin, Terraform, Helm, Argo CD, GitHub Actions, security/access hygiene, vCluster customer-zero).

## Constraints (agreed)
- Work under `/home/edrayel/dev/vcluster-prep/` (modular, no monolith).
- User is driver/lead; no autonomous major decisions.
- Missing CLIs may be installed later with explicit approval; preferred method: apt/snap (system).
- Local-first; no real cloud spend/credentials required for core proof.

## Build sequence (small, verifiable steps)

### Step 0 — Scaffold (DONE)
- Create directory skeleton + README + plan.
- Verify: `find . -maxdepth 2 -type d | sort` shows expected layout.

### Step 1 — Toolchain install (needs approval)
- Install: Go, kubectl, kind, terraform, helm (argocd CLI when Argo CD step starts).
- Verify: each `--version` command returns expected binary; record versions.

### Step 2 — Local Kubernetes cluster (kind)
- Add kind cluster config (1 control-plane + 1 worker, port mappings).
- `make cluster-up` / `make cluster-down`.
- Verify: `kubectl cluster-info`, `kubectl get nodes -o wide`.

### Step 3 — Terraform module (local-first)
- Terraform module that manages a Kubernetes namespace + RBAC/service-account config (local k8s provider) as IaC proof.
- Structure module so cloud backends (AWS/GCP/DO) are documented extension points (separate dirs/modules later).
- Verify: `terraform fmt -check`, `terraform validate`, `terraform plan`, `terraform apply` (local), `kubectl get ns/sa/rolebinding`.

### Step 4 — Sample service + Helm chart
- Minimal Go HTTP service (`/healthz`, `/metrics` placeholder, version) packaged as container.
- Helm chart (Deployment/Service/ConfigMap, resource limits, probes, service account).
- Verify: `helm lint`, `helm template`, deploy to kind, `kubectl rollout status`, curl health endpoint.

### Step 5 — GitOps with Argo CD
- Install Argo CD into kind (pinned version).
- Argo CD Application pointing at chart/manifests.
- Verify: app `Synced/Healthy`; change a value, commit locally, observe reconcile.

### Step 6 — GitHub Actions CI
- Workflow: fmt/lint/test, helm lint/template, terraform fmt/validate/plan (no real cloud), container build.
- Verify: `act` optional/local; otherwise YAML lint + command parity. (Push only when repo/remote decided.)

### Step 7 — vCluster customer-zero slice
- Install vCluster CLI; create a virtual cluster on kind; deploy sample workload inside it.
- Document isolation/tenancy tradeoffs, limits, and product feedback notes.
- Verify: `vcluster list/connect`, workload runs inside vcluster; host cluster shows isolation.

### Step 8 — Ops hardening notes/drills
- RBAC least-privilege example, secret handling pattern (no plaintext secrets), backup/restore drill (etcd snapshot or Velero-local note), patch/upgrade checklist.
- Verify: scripted drill commands + recorded outputs in `docs/02-runbook.md`.

## Acceptance (PoC 1 "done enough" for shortlist proof)
- Fresh-machine-local reproduction from README in <30 min (after tools installed).
- Evidence: command outputs/screenshots-notes, architecture/tradeoff doc, and a short "what this proves" section.
- Clean teardown.

## Open decisions (need your direction at the relevant step)
- Service to deploy in Step 4: tiny Go "agent-platform" placeholder (recommended, aligns with PoC 2) vs generic hello-service.
- CI target: local-only validation vs also create GitHub repo/remote under your account.
- vCluster distribution/version to pin (decide at Step 7 based on installed tooling).
