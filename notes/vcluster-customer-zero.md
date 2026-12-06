# vCluster Customer-Zero Notes

## Purpose
Use vCluster as the first consumer of this PoC platform (per JD "Customer Zero").

## Run (2026-12-06, kind-vcp1)
- Installed vcluster CLI `v0.38.0` (official linux-amd64 binary).
- Created virtual cluster: `vcluster --context kind-vcp1 create demo -n vcluster-demo --connect=false`.
- Verified control plane came up (demo-0 Running, synced CoreDNS pod Running).
- Connected and inspected virtual cluster namespaces: `default`, `kube-node-lease`, `kube-public`, `kube-system`.
- Deployed PoC service into the vcluster (Helm-rendered agent-platform manifests applied inside vcluster namespace `default`).
- Verified inside vcluster: rollout succeeded, pod `agent-platform-*` Running, service `agent-platform` ClusterIP; in-cluster curl returned `/healthz` ok and `/version` JSON.
- Host-cluster visibility: synced workload pod visible as `agent-platform-...-x-default-x-demo` in `vcluster-demo` namespace on `vcp1-worker` (host can observe, tenant gets isolated API view).
- Cleaned up: `vcluster delete demo -n vcluster-demo --delete-namespace` (namespace confirmed gone).

## Friction / issues observed
- **ServiceAccount coupling:** PoC Helm chart defaulted to `serviceAccount.create=false` (reusing Terraform-managed SA on host cluster). Inside a fresh vcluster that SA did not exist, causing `FailedCreate` (`serviceaccount "agent-platform" not found`). Fix: `--set serviceAccount.create=true`. Lesson: charts/manifests must declare dependencies explicitly; GitOps/Terraform-managed identities are environment-specific.
- **vcluster connect output is noisy/animated** (banner/logo) which makes scripted capture less clean; `--print`/`--silent`/non-interactive patterns may be preferable for automation.
- **No metrics-server in kind** (`kubectl top` unavailable) so resource measurement was via `docker stats`.

## What this proves (JD signal)
- Hands-on vCluster create/connect/deploy/delete workflow on a real Kubernetes cluster.
- Understands tenant isolation model at a basic level (separate API surface + synced workloads visible on host).
- Caught a real portability issue when moving a workload into a virtual cluster (identity dependency).

## Product/engineering feedback notes (customer zero)
- Good quickstart path (`create` + `connect`) worked on kind with minimal friction.
- For platform teams, a documented "deploy your platform baseline into a vcluster" pattern (SA/RBAC/CRDs/namespaces) would reduce first-run surprises.
- Resource footprint should be measured/guarded for local dev and constrained CI runners (this machine is resource-prone).

## Follow-ups (not done)
- Test stronger isolation settings/network policies/resource quotas per vcluster.
- Test syncing/hosting modes relevant to agent workloads (ephemeral per-agent/per-team vclusters).
- Evaluate Argo CD deploying into a vcluster endpoint (GitOps-to-tenant pattern).
- Measure CPU/memory overhead with metrics-server or Prometheus.
