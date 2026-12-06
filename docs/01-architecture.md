# Architecture / Tradeoffs (PoC 1)

## Status
Placeholder. Fill as components are built. Record decisions only after user direction.

## Planned components
- **kind**: local multi-node Kubernetes for admin/debug drills (fast, no cloud cost). Tradeoff: not a real multi-cloud estate; used to prove operational mechanics.
- **Terraform**: module structure for repeatable infra/config. Tradeoff: local k8s provider first; AWS/GCP/DO modules are extension points, not claimed as deployed production.
- **Helm**: package service deployment. Tradeoff: simple chart, values-driven.
- **Argo CD**: GitOps reconciliation loop. Tradeoff: adds operational surface but demonstrates desired-state model.
- **GitHub Actions**: CI gates. Tradeoff: local parity via Makefile to avoid CI-only behavior.
- **vCluster**: virtual clusters on host kind for tenancy/customer-zero. Tradeoff: evaluate isolation/overhead/multi-tenancy ergonomics.

## Decision log
| Date | Decision | Options considered | Why | Approved by |
|---|---|---|---|---|
| 2026-12-06 | Scaffold PoC 1 only | scaffold / install+scaffold / revise plan | establish structure before installs | user |
