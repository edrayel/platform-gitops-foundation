# Security / Access Notes (PoC 1)

## Principles
- Least-privilege RBAC for service accounts.
- No secrets in git; example env/templates only.
- Prefer pinned versions for cluster components.
- CI validates manifests/plans before apply.

## To implement
- Namespace + service account + role/rolebinding examples
- Secret handling pattern (K8s Secret for local demo; document external-secrets/Vault for real envs)
- GitHub Actions permissions scoped minimally
- Backup/restore drill checklist
