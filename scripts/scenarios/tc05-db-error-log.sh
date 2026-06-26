#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="${NAMESPACE:-tenant-a}"
CORRELATION_ID="${CORRELATION_ID:-tc-05-001}"

echo "TC05 DB error log scenario; expected signal: application_log_event and escalation/restart depending on AI response"
echo "Use a bad DATABASE_URL Secret in a temporary demo namespace or temporarily block DB egress, then verify /ready returns non-200."
echo "Prometheus query:"
echo 'db_connection_errors_total{namespace="'${NAMESPACE}'"}'

pnpm tsx scripts/build-ai-telemetry-payload.ts \
  --namespace "${NAMESPACE}" \
  --deployment ecommerce-api \
  --service ecommerce-api \
  --signal_name application_log_event \
  --value "Database connection unavailable after scrubbing" \
  --correlation_id "${CORRELATION_ID}"
