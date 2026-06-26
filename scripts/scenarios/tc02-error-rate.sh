#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="${NAMESPACE:-tenant-a}"
PORT="${PORT:-18081}"
CORRELATION_ID="${CORRELATION_ID:-tc-02-001}"

echo "TC02 error-rate spike in ${NAMESPACE}; expected action: RESTART_DEPLOYMENT or escalation"
kubectl -n "${NAMESPACE}" port-forward svc/ecommerce-api "${PORT}:3000" >/tmp/tc02-port-forward.log 2>&1 &
PF_PID=$!
trap 'kill ${PF_PID} >/dev/null 2>&1 || true' EXIT
sleep 3

curl -sS -X POST "http://127.0.0.1:${PORT}/debug/fault/error-rate" \
  -H "Content-Type: application/json" \
  -H "X-Correlation-Id: ${CORRELATION_ID}" \
  -d '{"error_rate":0.6}'

echo
echo "Prometheus query:"
echo 'sum(rate(http_requests_total{namespace="'${NAMESPACE}'",status=~"5.."}[5m])) / sum(rate(http_requests_total{namespace="'${NAMESPACE}'"}[5m]))'
pnpm tsx scripts/build-ai-telemetry-payload.ts \
  --namespace "${NAMESPACE}" \
  --deployment ecommerce-api \
  --service ecommerce-api \
  --signal_name service_error_rate \
  --value 0.6 \
  --correlation_id "${CORRELATION_ID}"
