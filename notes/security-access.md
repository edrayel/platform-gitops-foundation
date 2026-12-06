# Security / Access Notes (PoC 1)

## Principles
- Least privilege: service accounts get only required verbs/resources/namespaces.
- No secrets in git. Keep real values in local env/secret stores; commit only `.example` templates.
- Pin component versions (kind node, Helm chart versions, Terraform providers, CI actions).
- CI validates manifests/plans before apply; no auto-apply to real clusters.
- Prefer non-root workloads, read-only root FS, dropped capabilities, explicit resource limits.

## RBAC (implemented)
Terraform (`terraform/local-platform`) manages:
- `ServiceAccount` `agent-platform` in `vcp1-platform`
- `Role` `agent-platform-config-reader` (read-only: `get/list/watch` on `configmaps` only)
- `RoleBinding` binding role -> SA in same namespace

Verification (live drill, `scripts/rbac-check.sh`):
```sh
kubectl --context kind-vcp1 auth can-i list configmaps \
  --as=system:serviceaccount:vcp1-platform:agent-platform -n vcp1-platform   # yes
kubectl --context kind-vcp1 auth can-i get secrets \
  --as=system:serviceaccount:vcp1-platform:agent-platform -n vcp1-platform    # no
kubectl --context kind-vcp1 auth can-i create pods \
  --as=system:serviceaccount:vcp1-platform:agent-platform -n vcp1-platform    # no
```

## Secret handling pattern (local demo)
- Example manifest: `k8s/security/secret.example.yaml` (placeholder values only).
- Real secret creation (local): `kubectl -n vcp1-platform create secret generic agent-platform-env --from-literal=MODEL_API_KEY=... --dry-run=client -o yaml > .tmp/secret.yaml` then apply local file (never commit `.tmp/`).
- Workloads should consume secrets via `envFrom`/`secretKeyRef` or mounted files; never bake into images.
- Production direction (documented, not deployed): External Secrets Operator / Vault / cloud secret manager + short-lived credentials + rotation + audit.

## GitHub Actions / CI
- Workflow permissions are least-privilege (`contents: read`).
- No cloud credentials, no cluster credentials, no image push secrets in CI.
- Add environment protection / required reviewers before any deploy job (future).

## Gaps / next hardening
- NetworkPolicy (default deny + explicit allow).
- Pod Security Admission labels on namespace.
- Image provenance/signing (cosign), SBOM/scan.
- Audit logs, secret access alerts, runtime policy (OPA/Gatekeeper/Kyverno).
