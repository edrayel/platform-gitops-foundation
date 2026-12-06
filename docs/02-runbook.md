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
