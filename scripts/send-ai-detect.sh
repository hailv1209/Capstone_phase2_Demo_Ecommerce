#!/usr/bin/env bash
set -euo pipefail

: "${AI_BASE_URL:?Set AI_BASE_URL, for example http://localhost:8080}"

CDO_TENANT_ID="${CDO_TENANT_ID:-6c8b4b2b-4d45-4209-a1b4-4b532d56a31c}"
AWS_REGION="${AWS_REGION:-ap-southeast-1}"
AI_AUTH_MODE="${AI_AUTH_MODE:-local}"
PAYLOAD_FILE="${1:-}"

if [[ -z "${PAYLOAD_FILE}" ]]; then
  echo "Usage: $0 payload.json" >&2
  exit 1
fi

if [[ "${AI_AUTH_MODE}" == "sigv4" ]]; then
  echo "SigV4 mode requested for ${AWS_REGION}, but this demo script does not implement request signing." >&2
  echo "Use a real SigV4-capable client for final inter-service calls, or set AI_AUTH_MODE=local for stub/local testing." >&2
  exit 2
fi

CORRELATION_ID="$(node -e "const p=require('fs').readFileSync(process.argv[1],'utf8'); console.log(JSON.parse(p).correlation_id)" "${PAYLOAD_FILE}")"
IDEMPOTENCY_KEY="$(node -e "const p=require('fs').readFileSync(process.argv[1],'utf8'); console.log(JSON.parse(p).idempotency_key)" "${PAYLOAD_FILE}")"

curl -sS -X POST "${AI_BASE_URL%/}/v1/detect" \
  -H "Content-Type: application/json" \
  -H "X-Tenant-Id: ${CDO_TENANT_ID}" \
  -H "X-Correlation-Id: ${CORRELATION_ID}" \
  -H "Idempotency-Key: ${IDEMPOTENCY_KEY}" \
  --data-binary "@${PAYLOAD_FILE}"
