#!/usr/bin/env bash
set -euo pipefail

CTX="${CTX:-kind-vcp1}"
NS="${NS:-vcp1-platform}"
OUT_DIR="${OUT_DIR:-.tmp/backup/$NS}"

echo "== Backup drill (non-destructive) =="
echo "context=$CTX namespace=$NS out=$OUT_DIR"
mkdir -p "$OUT_DIR"

echo "-- export namespace resources --"
kubectl --context "$CTX" -n "$NS" get deploy,svc,sa,role,rolebinding,configmap -o yaml > "$OUT_DIR/resources.yaml"
kubectl --context "$CTX" get ns "$NS" -o yaml > "$OUT_DIR/namespace.yaml"
ls -lh "$OUT_DIR"/resources.yaml "$OUT_DIR"/namespace.yaml

echo "-- server-side dry-run restore validation --"
kubectl --context "$CTX" apply --dry-run=server -f "$OUT_DIR/namespace.yaml" >/dev/null
kubectl --context "$CTX" apply --dry-run=server -f "$OUT_DIR/resources.yaml" >/dev/null
echo "restore-dry-run=ok"
