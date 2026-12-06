# 01 — Platform / GitOps Foundation (vCluster prep PoC)

**Role signal:** vCluster Labs — Senior Platform Engineer, Agentic Infrastructure  
**Status:** scaffolded (no app code, no tool installs performed by this step)  
**Workspace:** `/home/edrayel/dev/vcluster-prep/01-platform-gitops-foundation`

## Goal
Build a small, reproducible platform foundation that proves hands-on capability for the JD's core baseline:

- Kubernetes administration (local kind cluster, RBAC, debugging, lifecycle)
- Terraform module(s) for infra/config surfaces
- Helm packaging + Argo CD GitOps deployment
- GitHub Actions CI (lint/test/build/scan/plan) for secure, repeatable environments
- vCluster "customer zero" slice (run vCluster on kind; document tenancy/isolation tradeoffs)

This PoC is **independent** from other PoCs under `/home/edrayel/dev/vcluster-prep/`.

## JD requirements mapped
| JD requirement | What this PoC will demonstrate |
|---|---|
| Kubernetes + Terraform fluency | kind cluster admin, Terraform module(s), plan/apply workflow |
| GitOps deployment with Helm and Argo CD | Helm chart + Argo CD Application managing a service |
| CI/CD in GitHub Actions | workflow for validate/test/build/scan/plan |
| Multi-cloud foundation mindset (AWS/GCP/DO) | cloud-agnostic module structure + documented extension points (no cloud spend required for local proof) |
| Backups, patching, access in order | RBAC examples, backup/restore drill, upgrade/patch checklist |
| Customer Zero (vCluster products) | run vCluster on kind, exercise tenancy flow, capture limits/feedback notes |

## Planned layout
```text
.
├── README.md
├── Makefile                 # entrypoints (to be added stepwise)
├── docs/
│   ├── 00-plan.md           # approved build plan + checkpoints
│   ├── 01-architecture.md   # components/tradeoffs (filled as built)
│   └── 02-runbook.md        # reproduce/verify/teardown
├── terraform/               # IaC modules (local-first, cloud extension points)
├── k8s/                     # kind config, RBAC, namespaces, raw manifests
├── helm/                    # Helm chart(s)
├── argocd/                  # Argo CD Application manifests
├── scripts/                 # small helpers (idempotent)
├── notes/
│   ├── vcluster-customer-zero.md
│   └── security-access.md
└── .github/workflows/       # CI pipeline (GitHub Actions)
```

## Prerequisites (current machine)
Present: Docker 29.9.2, Python 3.14.4, Node 24.22.2, npm/pnpm/bun, git/gh/jq/make.  
Missing (approved to install later, method: apt/snap/system): Go, kubectl, kind, terraform, helm, argocd CLI.

## Verification standard (per step)
- Every step has a command + expected result.
- No "done" without running the verification command.
- Local-first; no cloud credentials required for the core proof.
- Keep changes small and reversible (`make`/scripts will support teardown).

## Safety / scope rules
- No autonomous major architecture or scope changes; propose options first.
- No secrets committed; use local env files / example templates only.
- No cloud apply against real accounts unless explicitly requested.

## Next approved step
Step 0 (done): scaffold docs/dirs only.  
Step 1 (pending your approval): install missing CLIs via apt/snap (Go, kubectl, kind, terraform, helm) and record versions in `docs/02-runbook.md`.
