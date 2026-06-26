#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="${NAMESPACE:-tenant-a}"
PORT="${PORT:-18082}"
CORRELATION_ID="${CORRELATION_ID:-tc-03-001}"

echo "TC03 memory pressure in ${NAMESPACE}; expected action: PATCH_MEMORY_LIMIT"
kubectl -n "${NAMESPACE}" port-forward svc/ecommerce-api "${PORT}:3000" >/tmp/tc03-port-forward.log 2>&1 &
PF_PID=$!
trap 'kill ${PF_PID} >/dev/null 2>&1 || true' EXIT
sleep 3

curl -sS -X POST "http://127.0.0.1:${PORT}/debug/fault/memory" \
  -H "Content-Type: application/json" \
  -H "X-Correlation-Id: ${CORRELATION_ID}" \
  -d '{"megabytes":128}'

echo
echo "Prometheus query:"
echo 'container_memory_working_set_bytes{namespace="'${NAMESPACE}'",pod=~"ecommerce-api-.*"}'
pnpm tsx scripts/build-ai-telemetry-payload.ts \
  --namespace "${NAMESPACE}" \
  --deployment ecommerce-api \
  --service ecommerce-api \
  --signal_name container_resource_usage \
  --value 0.85 \
  --correlation_id "${CORRELATION_ID}"
