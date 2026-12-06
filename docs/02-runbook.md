# Runbook (PoC 1)

## Environment (observed 2026-12-06)
- OS: Linux (Ubuntu 26.04 resolute, amd64)
- Docker: 29.9.2 (daemon available)
- Python: 3.14.4
- Node: v24.22.2 / npm 11.19.1 / pnpm / bun present
- gh: 2.46.0

## Step 1 — Toolchain install (completed 2026-12-06, user-approved)
Method: apt/snap (system) for Go/kubectl/terraform/helm; kind via official upstream binary.

Commands run:
```sh
sudo apt-get update
sudo apt-get install -y golang-go
sudo snap install kubectl --classic
sudo snap install terraform --classic
sudo snap install helm3 --classic   # note: snap reported "--classic ignored for strictly confined snap helm3"
sudo snap alias helm3 helm
curl -fsSLo /tmp/kind https://kind.sigs.k8s.io/dl/v0.31.0/kind-linux-amd64
sudo install -m 0755 /tmp/kind /usr/local/bin/kind
```

Verified versions:
- `go version go1.26.8 linux/amd64` (`/usr/bin/go`, apt `golang-go` 2:1.26~1)
- `kubectl` Client v1.35.11 / Kustomize v5.7.1 (`/snap/bin/kubectl`, snap canonical)
- `Terraform v1.17.2 on linux_amd64` (`/snap/bin/terraform`, snap snapcrafters)
- `helm v3.12.0+gc9f554d` (`helm3` snap aliased to `helm`; publisher dt9394/terraform-snap, strictly confined)
- `kind v0.31.0 go1.25.5 linux/amd64` (`/usr/local/bin/kind`, upstream binary)

Notes / risks:
- Helm is v3.12.0 (chosen over v4 for ecosystem compatibility). Snap is strictly confined (`--classic` ignored) — watch for permission issues; if hit, we can switch to official Helm binary.
- `kind`/`vcluster`/`argocd` CLIs: kind installed; argocd+vcluster deferred to later steps.

## Verify scaffold
```sh
cd /home/edrayel/dev/vcluster-prep/01-platform-gitops-foundation
find . -maxdepth 3 -type d | sort
make status
```

## Teardown
TBD per component (cluster down, terraform destroy, helm uninstall, argocd uninstall).

## Step 2 — Local Kubernetes cluster (kind) (completed 2026-12-06, user-approved)
Config: `k8s/kind/cluster.yaml` (cluster `vcp1`, 1 control-plane + 1 worker, kindest/node:v1.35.0).

Commands run:
```sh
make cluster-up
# (nodes were NotReady immediately after create; became Ready after ~30s)
kubectl --context kind-vcp1 get nodes -o wide
```

Verified:
- control plane: `https://127.0.0.1:41657`
- `vcp1-control-plane` Ready, v1.35.0, containerd://2.2.0, Debian 12 (bookworm), 7.0.0-44-generic
- `vcp1-worker` Ready, v1.35.0, containerd://2.2.0

## Step 3 — Terraform local platform (completed 2026-12-06, user-approved)
Path: `terraform/local-platform` (provider `hashicorp/kubernetes` ~> 2.30, context `kind-vcp1`).

Commands run:
```sh
make tf-fmt
make tf-init
make tf-validate
make tf-plan
make tf-apply
kubectl --context kind-vcp1 get ns vcp1-platform --show-labels
kubectl --context kind-vcp1 -n vcp1-platform get sa,role,rolebinding
```

Verified:
- `terraform validate`: Success.
- Apply: 4 added (`namespace/vcp1-platform`, `serviceaccount/agent-platform`, `role/agent-platform-config-reader`, `rolebinding/agent-platform-config-reader`).
- Namespace labels include `app.kubernetes.io/managed-by=terraform`, `app.kubernetes.io/part-of=vcluster-prep-poc1`.
- Least-privilege demo: Role allows only get/list/watch on configmaps in `vcp1-platform`, bound to `agent-platform` SA.

## Step 4a — Agent-platform service (completed 2026-12-06, user-approved)
Path: `services/agent-platform` (Go 1.26.0 module `github.com/edrayel/vcluster-prep/agent-platform`).

What was added:
- `cmd/agent-platform/main.go` — entrypoint, JSON logs, SIGTERM graceful shutdown.
- `internal/server/server.go` — HTTP handlers: `/healthz`, `/readyz`, `/version`, `/`.
- `internal/server/server_test.go` — 4 unit tests.
- `Dockerfile` — multi-stage build (`golang:1.26.8-bookworm` -> `gcr.io/distroless/static-debian12:nonroot`), non-root.
- `Makefile` targets: `test`, `vet`, `build`, `docker-build`.

Verification:
```sh
cd services/agent-platform
go vet ./...
go test ./... -v
# PASS: TestHealthz, TestReadyz, TestReadyzNotReady, TestVersion (ok ... 0.003s)
```

## Step 4b — Helm chart + deploy to kind (completed 2026-12-06, user-approved)
Path: `helm/agent-platform` (chart v0.1.0).

Commands run:
```sh
make svc-docker-build                           # built local/agent-platform:dev
kind load docker-image local/agent-platform:dev --name vcp1
helm lint helm/agent-platform
helm template agent-platform helm/agent-platform -n vcp1-platform | kubectl --context kind-vcp1 apply -n vcp1-platform -f -
kubectl --context kind-vcp1 -n vcp1-platform rollout status deploy/agent-platform --timeout=120s
kubectl --context kind-vcp1 -n vcp1-platform get pods,svc -o wide
# in-cluster curl check:
kubectl --context kind-vcp1 -n vcp1-platform run curl-check --image=curlimages/curl:8.12.1 --restart=Never --rm -i --command -- sh -lc 'curl -sf http://agent-platform/healthz && echo && curl -sf http://agent-platform/readyz && echo && curl -sf http://agent-platform/version && echo'
```

Verified:
- `helm lint`: 1 chart linted, 0 failed.
- Rollout: `deployment "agent-platform" successfully rolled out`.
- Pod: `agent-platform-7f65fb4d7-4t97p` 1/1 Running on `vcp1-worker` (10.244.1.3).
- Service: `agent-platform` ClusterIP 10.96.78.169:80 -> 8080.
- Endpoints returned: `{"status":"ok"}`, `{"status":"ready"}`, version JSON (`name/agent-platform`, `version/dev`, `commit/none`).

Issue/fix recorded:
- Initial deploy failed with `CreateContainerConfigError`: `runAsNonRoot` + image non-numeric user (`nonroot`). Fix: set `podSecurityContext.runAsUser/runAsGroup: 65532` in chart values.
- `helm` snap (strictly confined) could not read `~/.kube/config` (`permission denied`) and `helm --kube-context` failed (`context ... does not exist`); workaround used: `helm template | kubectl apply`. Needs decision: switch to official Helm binary or adjust snap permissions.

## Helm fix (completed 2026-12-06, user-approved)
Issue: snap `helm3` (strictly confined) could not read `~/.kube/config`.
Fix:
```sh
sudo snap unalias helm
curl -fsSLo /tmp/helm.tar.gz https://get.helm.sh/helm-v3.12.0-linux-amd64.tar.gz
tar -xzf /tmp/helm.tar.gz -C /tmp
sudo install -m 0755 /tmp/linux-amd64/helm /usr/local/bin/helm
helm version --short   # v3.12.0+gc9f554d
helm --kube-context kind-vcp1 list -A   # works (no releases)
```

## Step 5 — Argo CD GitOps (completed 2026-12-06, user-approved)
Approvals: fix Helm via official binary, install Argo CD via Helm, create private GitHub repo `edrayel/platform-gitops-foundation` and push.

Helm fix (prereq):
- Removed confined snap alias; installed official Helm v3.12.0 binary at `/usr/local/bin/helm`.
- Verified `helm --kube-context kind-vcp1 list -A` works.

Argo CD install:
```sh
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update argo
kubectl --context kind-vcp1 create namespace argocd --dry-run=client -o yaml | kubectl --context kind-vcp1 apply -f -
helm --kube-context kind-vcp1 upgrade --install argocd argo/argo-cd \
  --namespace argocd --version 10.20.4 -f argocd/values.yaml --wait --timeout 300s
kubectl --context kind-vcp1 -n argocd get pods
```

Verified:
- Argo CD Helm release `argocd` deployed (chart `argo-cd-10.20.4`, app `v3.6.4`), namespace `argocd`.
- Pods: `application-controller` Running, `repo-server` Running, `server` Running, `redis` Running, `redis-secret-init` Completed. (applicationSet/notifications/dex disabled for local resource limits.)

GitOps wiring:
- Initialized local git repo (`main`), set repo-local identity (`Edward Rajah <edrayel@edwardrajah.com>`).
- Created private GitHub repo `edrayel/platform-gitops-foundation` and pushed (initial scaffold commit + Argo CD wiring commit).
- `argocd/application-agent-platform.yaml` points to `https://github.com/edrayel/platform-gitops-foundation.git`, path `helm/agent-platform`, automated prune+selfHeal.
- Private-repo access: created Argo CD repository Secret `repo-platform-gitops-foundation` (label `argocd.argoproj.io/secret-type=repository`) using `gh auth token` at install time. **Token not stored in git; secret exists only in-cluster.** For production/prettier setup, replace with a scoped deploy key or GitHub App.

Application verification:
```sh
kubectl --context kind-vcp1 apply -f argocd/application-agent-platform.yaml
kubectl --context kind-vcp1 -n argocd annotate application agent-platform argocd.argoproj.io/refresh=hard --overwrite
kubectl --context kind-vcp1 -n argocd get applications.argoproj.io agent-platform -o wide
```
- Result: `Synced | Healthy | d4a7c18b5f35e568f33e7274e87e8170ce0ad972` (revision matches pushed commit).
- Managed workload remained healthy: `agent-platform` pod 1/1 Running in `vcp1-platform`, service `10.96.78.169:80`.

Notes:
- Argo CD adds ~5 pods; monitor memory on this resource-constrained machine.
- Repo is private (neutral name, reusable for similar roles) — not vCluster-specific.

## Step 6 — GitHub Actions CI (local-safe) (completed 2026-12-06, user-approved)
Scope chosen: local-safe CI only, no repo setting changes. Repo is public.

Added: `.github/workflows/ci.yml` (push/PR to `main`, `permissions: contents: read`, cancel-in-progress).
Jobs:
- **Go (fmt/vet/test):** `setup-go` from `services/agent-platform/go.mod` (cache disabled; no go.sum), `gofmt -l` check, `go vet ./...`, `go test ./... -count=1`.
- **Terraform (fmt/validate):** Terraform `1.17.2`, `fmt -check -recursive`, `init -backend=false -input=false`, `validate` (no plan/apply, no cluster).
- **Helm (lint/template):** Helm `v3.12.0`, `helm lint`, `helm template`.
- **Docker build:** `docker build -t local/agent-platform:ci services/agent-platform` (no push).

Local parity checks run before push:
- `gofmt` (fixed one formatting issue in `internal/server/server.go`), `go vet ./...`, `go test ./... -count=1` — PASS.
- `terraform fmt -check -recursive`, `terraform init -backend=false`, `terraform validate` — PASS.
- `helm lint` + `helm template` — PASS (0 failed; 90 lines rendered).

Remote run:
- Pushed commit `18125cb`. GitHub Actions run `47675186164` failed to start (all jobs) with annotation: **"The job was not started because your account is locked due to a billing issue."** (not a workflow failure). Re-run after the account billing issue is resolved.

## Step 7 — vCluster customer-zero slice (completed 2026-12-06, user-approved)
CLI: `vcluster version 0.38.0` (installed to `/usr/local/bin/vcluster`).

Commands run:
```sh
vcluster --context kind-vcp1 create demo -n vcluster-demo --connect=false
kubectl --context kind-vcp1 -n vcluster-demo get pods -o wide
vcluster --context kind-vcp1 connect demo -n vcluster-demo -- kubectl get ns
helm template agent-platform helm/agent-platform -n default --set serviceAccount.create=true --set serviceAccount.name=agent-platform \
  | vcluster --context kind-vcp1 connect demo -n vcluster-demo -- kubectl apply -n default -f -
vcluster --context kind-vcp1 connect demo -n vcluster-demo -- kubectl -n default rollout status deploy/agent-platform --timeout=120s
vcluster --context kind-vcp1 connect demo -n vcluster-demo -- kubectl -n default run curl-check --image=curlimages/curl:8.12.1 --restart=Never --rm -i --command -- sh -lc 'curl -sf http://agent-platform/healthz && echo && curl -sf http://agent-platform/version && echo'
kubectl --context kind-vcp1 -n vcluster-demo get pods -o wide   # host view (synced names)
vcluster --context kind-vcp1 list
vcluster --context kind-vcp1 delete demo -n vcluster-demo --delete-namespace
```

Verified:
- vcluster `demo` (ns `vcluster-demo`) Running on kind-vcp1; vcluster control plane pod `demo-0` 1/1 Running.
- Virtual cluster API reachable; namespaces present (`default/kube-node-lease/kube-public/kube-system`).
- `agent-platform` deployed inside vcluster default namespace: rollout succeeded, pod 1/1 Running, service ClusterIP; `/healthz` => `{"status":"ok"}`, `/version` returned JSON.
- Host-cluster observability confirmed: synced pod name visible on host as `agent-platform-c546c85d4-z572n-x-default-x-demo` (node `vcp1-worker`).
- Cleanup complete: vcluster deleted and namespace removed.

Issue/fix recorded:
- Initial in-vcluster deploy failed (`FailedCreate`: `serviceaccount "agent-platform" not found`) because chart default reuses Terraform-managed SA from host cluster. Fixed by setting `serviceAccount.create=true` for the vcluster deployment. Captured in `notes/vcluster-customer-zero.md`.

## Step 8 — Ops hardening drills (completed 2026-12-06, user-approved)
Scope: RBAC least-privilege check, secret-handling pattern (example only), backup/restore dry-run drill, patch/upgrade checklist. No destructive restore, no real secrets committed.

Files added:
- `notes/security-access.md` (RBAC evidence + secret-handling pattern)
- `notes/ops-hardening.md` (backup/restore + patch/upgrade checklist, etcd/Velero notes)
- `k8s/security/secret.example.yaml` (placeholder only)
- `scripts/rbac-check.sh`, `scripts/backup-drill.sh` (executable)
- Makefile targets: `rbac-check`, `backup-drill`

### RBAC drill
Command:
```sh
make rbac-check
```
Result (as `system:serviceaccount:vcp1-platform:agent-platform`, ns `vcp1-platform`):
```text
list     configmaps           yes
get      configmaps           yes
watch    configmaps           yes
get      secrets              no
list     secrets              no
create   pods                 no
delete   pods                 no
patch    deployments          no
```
Note: `kubectl auth can-i` returns exit code 1 for "no"; script handles this and only fails on unexpected output.

### Backup/restore drill (non-destructive)
Command:
```sh
make backup-drill
```
Result:
```text
exported: .tmp/backup/vcp1-platform/resources.yaml (11K)
exported: .tmp/backup/vcp1-platform/namespace.yaml (430B)
kubectl apply --dry-run=server -f namespace.yaml/resources.yaml => restore-dry-run=ok
```
Warnings: `last-applied-configuration` annotation missing on some resources (expected for resources created by Terraform/Helm, not `kubectl apply`); server-side dry-run still validated the manifests. Backup artifacts remain local in `.tmp/` (gitignored).

### Patch/upgrade checklist
See `notes/ops-hardening.md` (version inventory, one-component-at-a-time upgrade, CI gates, rollback via Git/Argo CD, post-patch smoke checks).
