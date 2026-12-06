# Ops Hardening Notes (PoC 1)

## Backup / restore (local kind drill)
- Script: `scripts/backup-drill.sh`
- What it does (non-destructive):
  1. Exports `vcp1-platform` namespace resources (deploy/svc/sa/role/rolebinding/configmap) to `.tmp/backup/`.
  2. Exports namespace object.
  3. Verifies "restore" by `kubectl apply --dry-run=server -f ...` (API-server validation, no mutation).
- Why dry-run: avoids disrupting the running cluster; proves manifests are replayable.
- Real restore options:
  - **GitOps restore:** re-sync Argo CD app from Git (preferred for declarative resources).
  - **Velero:** backup/restore namespaces/PVs/schedules (needs object storage).
  - **etcd snapshot** (control-plane): `etcdctl snapshot save` for disaster recovery of cluster state (kind control-plane container access required).

## Backup/restore checklist
- [ ] Confirm source of truth (Git + Terraform state) is current.
- [ ] Export/verify backup artifact (`scripts/backup-drill.sh`).
- [ ] Verify manifests server-apply cleanly (`--dry-run=server`).
- [ ] For real incidents: isolate blast radius, restore namespace/app, verify health endpoints, reconcile via Argo CD.
- [ ] Record RPO/RTO and test restore periodically.

## Patching / upgrade checklist (kind + components)
- [ ] Check versions: Kubernetes node image, Helm chart, Argo CD, Terraform providers, Go base image.
- [ ] Read changelog/release notes for breaking changes.
- [ ] Bump one component at a time in a branch; run CI (fmt/lint/test/template/validate).
- [ ] For kind: `kind create cluster` with new `kindest/node` image in a throwaway cluster first; validate workloads.
- [ ] For Helm/Argo CD: `helm template` diff, then upgrade in non-prod; watch rollout/health.
- [ ] For Terraform providers: `terraform init -upgrade`, review plan, apply in controlled env.
- [ ] Rollback plan: previous image/chart/version pinned; Git revert; Argo CD sync to known-good revision.
- [ ] After patch: run smoke checks (`/healthz`, `argocd app get`, `kubectl get pods -A`).

## Access / secrets hygiene
- No kubeconfig/credentials committed (`.gitignore` covers kubeconfig/env/tfstate).
- Rotate tokens used for Argo CD private-repo access (current PoC used local gh token to create in-cluster secret; replace with deploy key/GitHub App).
- Use short-lived credentials for CI/cloud; avoid long-lived personal tokens in automation.
