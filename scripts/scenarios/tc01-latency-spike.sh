#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="${NAMESPACE:-tenant-a}"
PORT="${PORT:-18080}"
CORRELATION_ID="${CORRELATION_ID:-tc-01-001}"

echo "TC01 latency spike in ${NAMESPACE}; expected action: RESTART_DEPLOYMENT"
kubectl -n "${NAMESPACE}" port-forward svc/ecommerce-api "${PORT}:3000" >/tmp/tc01-port-forward.log 2>&1 &
PF_PID=$!
trap 'kill ${PF_PID} >/dev/null 2>&1 || true' EXIT
sleep 3

curl -sS -X POST "http://127.0.0.1:${PORT}/debug/fault/latency" \
  -H "Content-Type: application/json" \
  -H "X-Correlation-Id: ${CORRELATION_ID}" \
  -d '{"latency_ms":1800}'

echo
echo "Prometheus query:"
echo 'histogram_quantile(0.95, rate(http_request_duration_seconds_bucket{namespace="'${NAMESPACE}'"}[5m]))'
pnpm tsx scripts/build-ai-telemetry-payload.ts \
  --namespace "${NAMESPACE}" \
  --deployment ecommerce-api \
  --service ecommerce-api \
  --signal_name service_latency_p95 \
  --value 1.8 \
  --correlation_id "${CORRELATION_ID}"
