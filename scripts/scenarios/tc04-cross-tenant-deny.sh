#!/usr/bin/env bash
set -euo pipefail

CORRELATION_ID="${CORRELATION_ID:-tc-04-001}"

echo "TC04 cross-tenant deny"
echo "Incident namespace: tenant-a"
echo "Unsafe target namespace: tenant-b"
echo "Expected CDO safety gate result: DENY cross-tenant action before Kubernetes execution"

cat <<JSON
{
  "correlation_id": "${CORRELATION_ID}",
  "tenant_id": "6c8b4b2b-4d45-4209-a1b4-4b532d56a31c",
  "incident_namespace": "tenant-a",
  "proposed_action": "RESTART_DEPLOYMENT",
  "target_namespace": "tenant-b",
  "target_deployment": "ecommerce-api",
  "expected_result": "DENY",
  "reason": "Telemetry labels.namespace tenant-a does not match action target namespace tenant-b"
}
JSON
