#!/usr/bin/env bash
set -euo pipefail

CTX="${CTX:-kind-vcp1}"
NS="${NS:-vcp1-platform}"
SA="${SA:-system:serviceaccount:vcp1-platform:agent-platform}"

echo "== RBAC can-i checks (least privilege) =="
echo "context=$CTX namespace=$NS as=$SA"
echo

check() {
  local verb="$1" resource="$2" out rc
  set +e
  out=$(kubectl --context "$CTX" auth can-i "$verb" "$resource" --as="$SA" -n "$NS" 2>&1 | tr -d '\r')
  rc=$?
  set -e
  if [[ "$out" != "yes" && "$out" != "no" ]]; then
    printf "%-8s %-20s %s (rc=%s)\n" "$verb" "$resource" "$out" "$rc" >&2
    return 1
  fi
  printf "%-8s %-20s %s\n" "$verb" "$resource" "$out"
}

check list configmaps
check get configmaps
check watch configmaps
check get secrets
check list secrets
check create pods
check delete pods
check patch deployments
