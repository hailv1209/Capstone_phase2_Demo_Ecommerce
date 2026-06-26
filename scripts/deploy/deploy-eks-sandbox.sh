#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP_DIR="${ROOT_DIR}/.tmp/deploy"
RENDER_DIR="${TMP_DIR}/rendered-manifests"
LOG_DIR="${TMP_DIR}/logs"
REPORT_TMP="${TMP_DIR}/DEPLOY_REPORT.md"
REPORT_DOCS="${ROOT_DIR}/docs/LAST_EKS_DEPLOY_REPORT.md"
TF_DIR="${ROOT_DIR}/infra/envs/dev"
TFPLAN="${TMP_DIR}/tfplan"
TF_OUTPUTS="${TMP_DIR}/terraform-outputs.json"
AI_PAYLOAD="${TMP_DIR}/ai-telemetry-sample.json"
PROM_QUERY_RESULT="${TMP_DIR}/prometheus-query.json"
START_TS="$(date -u +"%Y-%m-%dT%H:%M:%S.%3NZ")"
CURRENT_PHASE="preflight"

mkdir -p "${TMP_DIR}" "${LOG_DIR}"

append_report() {
  printf '%s\n' "$*" >> "${REPORT_TMP}"
}

log() {
  printf '[%s] %s\n' "$(date -u +"%H:%M:%SZ")" "$*"
}

fail() {
  local msg="$1"
  trap - ERR
  log "ERROR: ${msg}"
  append_report ""
  append_report "## Failure"
  append_report ""
  append_report "- Phase: ${CURRENT_PHASE}"
  append_report "- Error: ${msg}"
  append_report "- Retry: \`bash scripts/deploy/deploy-eks-sandbox.sh\`"
  cp "${REPORT_TMP}" "${REPORT_DOCS}" 2>/dev/null || true
  exit 1
}

trap 'fail "Unexpected error on or near line ${LINENO}."' ERR

run_report() {
  local title="$1"
  shift
  local log_file="${LOG_DIR}/$(echo "${title}" | tr " /:" "---" | tr -cd "[:alnum:]_.-").log"
  log "${title}"
  append_report ""
  append_report "### ${title}"
  append_report ""
  append_report '```text'
  set +e
  "$@" 2>&1 | tee "${log_file}" | tee -a "${REPORT_TMP}"
  local status=${PIPESTATUS[0]}
  set -e
  append_report '```'
  if [[ "${status}" -ne 0 ]]; then
    fail "Command failed during '${title}' with exit code ${status}. See ${log_file}."
  fi
}

mask_host() {
  local value="${1:-}"
  if [[ -z "${value}" ]]; then
    echo ""
    return
  fi
  local prefix="${value%%.*}"
  echo "${prefix}.<masked>"
}

require_tool() {
  command -v "$1" >/dev/null 2>&1 || fail "Missing required tool: $1"
}

require_env() {
  local name="$1"
  [[ -n "${!name:-}" ]] || fail "Missing required environment variable: ${name}"
}

tf_output_raw() {
  local name="$1"
  (cd "${TF_DIR}" && terraform output -raw "${name}" 2>/dev/null) || return 1
}

node_json_get() {
  local file="$1"
  local path="$2"
  node - "$file" "$path" <<'NODE'
const fs = require('fs');
const [file, path] = process.argv.slice(2);
const data = JSON.parse(fs.readFileSync(file, 'utf8'));
let value = data;
for (const part of path.split('.')) value = value?.[part];
if (value === undefined || value === null || value === '') process.exit(1);
console.log(value);
NODE
}

init_report() {
  cat > "${REPORT_TMP}" <<EOF
# EKS Sandbox Deploy Report

- Timestamp: ${START_TS}
- AWS region: ${AWS_REGION:-unset}
- Image tag: ${IMAGE_TAG:-unset}
- Repo: ${ROOT_DIR}

EOF
}

phase_preflight() {
  CURRENT_PHASE="Phase 1 - Preflight"
  init_report

  for tool in aws terraform kubectl helm docker pnpm node git curl; do
    require_tool "${tool}"
  done

  if ! docker info >/dev/null 2>&1; then
    fail "Docker daemon is not running. Start Docker Desktop, wait until it is ready, then retry."
  fi

  require_env AWS_REGION
  require_env AWS_ACCOUNT_ID
  require_env IMAGE_TAG
  require_env CONFIRM_AWS_DEPLOY

  if [[ "${CONFIRM_AWS_DEPLOY}" != "yes" ]]; then
    fail "This script will create AWS resources and may incur cost. Set CONFIRM_AWS_DEPLOY=yes to continue."
  fi

  # Require DB passwords before Terraform so RDS is created with a known non-committed password.
  require_env RDS_MASTER_PASSWORD
  export RDS_MASTER_USERNAME="${RDS_MASTER_USERNAME:-postgres_admin}"
  export DB_APP_USERNAME="${DB_APP_USERNAME:-ecommerce_app}"
  require_env DB_APP_PASSWORD

  if ! [[ "${RDS_MASTER_USERNAME}" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
    fail "RDS_MASTER_USERNAME must be a safe PostgreSQL identifier."
  fi
  if ! [[ "${DB_APP_USERNAME}" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
    fail "DB_APP_USERNAME must be a safe PostgreSQL identifier."
  fi

  run_report "git status --short" git -C "${ROOT_DIR}" status --short

  local sensitive_tracked
  sensitive_tracked="$(
    git -C "${ROOT_DIR}" ls-files \
      | grep -E '(^|/)(\.env$|\.env\.(local|development|production|staging|test)$|terraform\.tfvars$|.*\.tfstate(\..*)?$|kubeconfig$)|(^|/)\.terraform/' \
      || true
  )"

  if [[ -n "${sensitive_tracked}" ]]; then
    append_report ""
    append_report "Sensitive tracked files detected:"
    append_report '```text'
    append_report "${sensitive_tracked}"
    append_report '```'
    fail "Sensitive files are tracked by git. Remove them from tracking before deploy."
  fi

  local sensitive_status
  sensitive_status="$(git -C "${ROOT_DIR}" status --short --untracked-files=all | grep -E '(^| )(\.env($|\.|/)|.*\.tfstate(\..*)?$|terraform\.tfvars$|.*kubeconfig$|.*secret.*\.ya?ml$)' | grep -vE '\.example\.ya?ml$' || true)"
  if [[ -n "${sensitive_status}" ]]; then
    append_report ""
    append_report "Potential sensitive files in working tree:"
    append_report '```text'
    append_report "${sensitive_status}"
    append_report '```'
    fail "Potential sensitive file is present in git status. Move it outside the repo or add a safe example suffix."
  fi

  append_report ""
  append_report "Preflight passed."
}

phase_terraform() {
  CURRENT_PHASE="Phase 2 - Terraform apply"
  export TF_VAR_rds_username="${RDS_MASTER_USERNAME}"
  export TF_VAR_rds_master_password="${RDS_MASTER_PASSWORD}"

  run_report "terraform init" terraform -chdir="${TF_DIR}" init
  run_report "terraform fmt -recursive" terraform -chdir="${ROOT_DIR}/infra" fmt -recursive
  run_report "terraform validate" terraform -chdir="${TF_DIR}" validate
  run_report "terraform plan" terraform -chdir="${TF_DIR}" plan -out="${TFPLAN}"
  run_report "terraform apply" terraform -chdir="${TF_DIR}" apply -auto-approve "${TFPLAN}"
  terraform -chdir="${TF_DIR}" output -json > "${TF_OUTPUTS}"
  rm -f "${TFPLAN}"

  EKS_CLUSTER_NAME="$(tf_output_raw eks_cluster_name || true)"
  ECOMMERCE_API_ECR_REPOSITORY_URL="$(tf_output_raw ecommerce_api_ecr_repository_url || true)"
  ECOMMERCE_WEB_ECR_REPOSITORY_URL="$(tf_output_raw ecommerce_web_ecr_repository_url || true)"
  RDS_ENDPOINT="$(tf_output_raw rds_endpoint || true)"
  RDS_PORT="$(tf_output_raw rds_port || true)"
  RDS_DATABASE_NAME="$(tf_output_raw rds_database_name || true)"
  AUDIT_BUCKET_NAME="$(tf_output_raw audit_bucket_name || true)"
  IDEMPOTENCY_TABLE_NAME="$(tf_output_raw idempotency_table_name || true)"

  [[ -n "${EKS_CLUSTER_NAME}" ]] || fail "Missing Terraform output: eks_cluster_name"
  [[ -n "${ECOMMERCE_API_ECR_REPOSITORY_URL}" ]] || fail "Missing Terraform output: ecommerce_api_ecr_repository_url"
  [[ -n "${ECOMMERCE_WEB_ECR_REPOSITORY_URL}" ]] || fail "Missing Terraform output: ecommerce_web_ecr_repository_url"
  [[ -n "${RDS_ENDPOINT}" ]] || fail "Missing Terraform output: rds_endpoint"
  [[ -n "${RDS_PORT}" ]] || fail "Missing Terraform output: rds_port"

  append_report ""
  append_report "## Terraform Outputs"
  append_report ""
  append_report "- EKS cluster: \`${EKS_CLUSTER_NAME}\`"
  append_report "- Backend ECR: \`${ECOMMERCE_API_ECR_REPOSITORY_URL}\`"
  append_report "- Frontend ECR: \`${ECOMMERCE_WEB_ECR_REPOSITORY_URL}\`"
  append_report "- RDS endpoint: \`$(mask_host "${RDS_ENDPOINT}")\`"
  append_report "- RDS port: \`${RDS_PORT}\`"
  append_report "- Initial RDS database: \`${RDS_DATABASE_NAME:-unknown}\`"
  append_report "- Audit bucket: \`${AUDIT_BUCKET_NAME:-unknown}\`"
  append_report "- Idempotency table: \`${IDEMPOTENCY_TABLE_NAME:-unknown}\`"
}

phase_kubeconfig() {
  CURRENT_PHASE="Phase 3 - kubeconfig"
  run_report "aws eks update-kubeconfig" aws eks update-kubeconfig --region "${AWS_REGION}" --name "${EKS_CLUSTER_NAME}"
  run_report "kubectl get nodes" kubectl get nodes
  run_report "kubectl get ns" kubectl get ns
}

phase_build_push() {
  CURRENT_PHASE="Phase 4 - Build and push images"
  export ECOMMERCE_API_IMAGE="${ECOMMERCE_API_ECR_REPOSITORY_URL}:${IMAGE_TAG}"
  export ECOMMERCE_WEB_IMAGE="${ECOMMERCE_WEB_ECR_REPOSITORY_URL}:${IMAGE_TAG}"
  export NEXT_PUBLIC_API_URL="${NEXT_PUBLIC_API_URL:-http://ecommerce-api.tenant-a.svc.cluster.local:3000}"

  (cd "${ROOT_DIR}" && run_report "Build and push ECR images" bash scripts/ecr-build-push.sh)
  run_report "Render manifests" bash "${ROOT_DIR}/scripts/deploy/render-manifests.sh"

  append_report ""
  append_report "## Images"
  append_report ""
  append_report "- Backend: \`${ECOMMERCE_API_IMAGE}\`"
  append_report "- Frontend: \`${ECOMMERCE_WEB_IMAGE}\`"
}

phase_namespaces_rbac() {
  CURRENT_PHASE="Phase 5 - Namespaces and RBAC"
  run_report "Apply namespaces" kubectl apply -f "${ROOT_DIR}/manifests/namespaces/"
  run_report "Apply RBAC" kubectl apply -f "${ROOT_DIR}/manifests/rbac/"
  run_report "Verify namespaces" kubectl get ns tenant-a tenant-b platform monitoring

  RBAC_TENANT_A="$(kubectl auth can-i patch deployments -n tenant-a --as=system:serviceaccount:platform:cdo-self-heal-executor)"
  RBAC_TENANT_B="$(kubectl auth can-i patch deployments -n tenant-b --as=system:serviceaccount:platform:cdo-self-heal-executor)"
  RBAC_DELETE_NS="$(kubectl auth can-i delete namespaces --as=system:serviceaccount:platform:cdo-self-heal-executor)"

  append_report ""
  append_report "## RBAC Checks"
  append_report ""
  append_report "- Patch deployments tenant-a: \`${RBAC_TENANT_A}\`"
  append_report "- Patch deployments tenant-b: \`${RBAC_TENANT_B}\`"
  append_report "- Delete namespaces: \`${RBAC_DELETE_NS}\`"

  [[ "${RBAC_TENANT_A}" == "yes" ]] || fail "RBAC check failed: executor cannot patch deployments in tenant-a."
  [[ "${RBAC_TENANT_B}" == "yes" ]] || fail "RBAC check failed: executor cannot patch deployments in tenant-b."
  [[ "${RBAC_DELETE_NS}" == "no" ]] || fail "RBAC check failed: executor can delete namespaces."
}

phase_db_init() {
  CURRENT_PHASE="Phase 6 - RDS database init"
  local job_name="db-init-$(date +%s)"
  local secret_name="db-init-credentials"
  local job_file="${TMP_DIR}/db-init-job.yaml"

  kubectl -n platform create secret generic "${secret_name}" \
    --from-literal=RDS_MASTER_PASSWORD="${RDS_MASTER_PASSWORD}" \
    --from-literal=DB_APP_PASSWORD="${DB_APP_PASSWORD}" \
    --dry-run=client -o yaml | kubectl apply -f -

  cat > "${job_file}" <<EOF
apiVersion: batch/v1
kind: Job
metadata:
  name: ${job_name}
  namespace: platform
  labels:
    app: db-init
    app.kubernetes.io/part-of: self-heal-engine
spec:
  backoffLimit: 1
  template:
    spec:
      restartPolicy: Never
      containers:
        - name: psql
          image: postgres:16-alpine
          env:
            - name: RDS_ENDPOINT
              value: "${RDS_ENDPOINT}"
            - name: RDS_PORT
              value: "${RDS_PORT}"
            - name: RDS_MASTER_USERNAME
              value: "${RDS_MASTER_USERNAME}"
            - name: DB_APP_USERNAME
              value: "${DB_APP_USERNAME}"
            - name: RDS_MASTER_PASSWORD
              valueFrom:
                secretKeyRef:
                  name: ${secret_name}
                  key: RDS_MASTER_PASSWORD
            - name: DB_APP_PASSWORD
              valueFrom:
                secretKeyRef:
                  name: ${secret_name}
                  key: DB_APP_PASSWORD
          command: ["/bin/sh", "-c"]
          args:
            - |
              set -eu
              case "\${DB_APP_USERNAME}" in (*[!A-Za-z0-9_]*|"") echo "Unsafe DB_APP_USERNAME" >&2; exit 1;; esac
              export PGPASSWORD="\${RDS_MASTER_PASSWORD}"
              run_psql() {
                psql -v ON_ERROR_STOP=1 --host "\${RDS_ENDPOINT}" --port "\${RDS_PORT}" --username "\${RDS_MASTER_USERNAME}" --dbname postgres "\$@"
              }
              if [ "\$(run_psql -Atc "SELECT 1 FROM pg_roles WHERE rolname='\${DB_APP_USERNAME}'")" != "1" ]; then
                run_psql -v app_password="\${DB_APP_PASSWORD}" -c "CREATE USER \\"\${DB_APP_USERNAME}\\" WITH PASSWORD :'app_password'"
              else
                run_psql -v app_password="\${DB_APP_PASSWORD}" -c "ALTER USER \\"\${DB_APP_USERNAME}\\" WITH PASSWORD :'app_password'"
              fi
              for db in ecommerce_tenant_a ecommerce_tenant_b; do
                if [ "\$(run_psql -Atc "SELECT 1 FROM pg_database WHERE datname='\${db}'")" != "1" ]; then
                  run_psql -c "CREATE DATABASE \\"\${db}\\" OWNER \\"\${DB_APP_USERNAME}\\""
                fi
                psql -v ON_ERROR_STOP=1 --host "\${RDS_ENDPOINT}" --port "\${RDS_PORT}" --username "\${RDS_MASTER_USERNAME}" --dbname "\${db}" \
                  -c "GRANT ALL PRIVILEGES ON DATABASE \\"\${db}\\" TO \\"\${DB_APP_USERNAME}\\"" \
                  -c "GRANT ALL ON SCHEMA public TO \\"\${DB_APP_USERNAME}\\"" \
                  -c "ALTER SCHEMA public OWNER TO \\"\${DB_APP_USERNAME}\\""
              done
              echo "RDS tenant database init completed"
EOF

  run_report "Apply DB init job" kubectl apply -f "${job_file}"
  if ! kubectl wait --for=condition=complete "job/${job_name}" -n platform --timeout=300s; then
    kubectl describe "job/${job_name}" -n platform || true
    kubectl logs -n platform "job/${job_name}" || true
    fail "DB init job failed."
  fi
  run_report "DB init job logs" kubectl logs -n platform "job/${job_name}"

  if [[ "${KEEP_DB_INIT_JOB:-no}" != "yes" ]]; then
    kubectl delete job "${job_name}" -n platform --ignore-not-found=true >/dev/null
    kubectl delete secret "${secret_name}" -n platform --ignore-not-found=true >/dev/null
  fi
}

phase_db_secrets() {
  CURRENT_PHASE="Phase 7 - Kubernetes DATABASE_URL secrets"
  local db_url_a="postgresql://${DB_APP_USERNAME}:${DB_APP_PASSWORD}@${RDS_ENDPOINT}:${RDS_PORT}/ecommerce_tenant_a"
  local db_url_b="postgresql://${DB_APP_USERNAME}:${DB_APP_PASSWORD}@${RDS_ENDPOINT}:${RDS_PORT}/ecommerce_tenant_b"

  kubectl -n tenant-a create secret generic ecommerce-db \
    --from-literal=DATABASE_URL="${db_url_a}" \
    --dry-run=client -o yaml | kubectl apply -f -
  kubectl -n tenant-b create secret generic ecommerce-db \
    --from-literal=DATABASE_URL="${db_url_b}" \
    --dry-run=client -o yaml | kubectl apply -f -

  append_report ""
  append_report "## Database Secrets"
  append_report ""
  append_report "- tenant-a/ecommerce-db: created or updated"
  append_report "- tenant-b/ecommerce-db: created or updated"
  append_report "- DATABASE_URL values are masked and omitted from this report."
}

wait_job_or_fail() {
  local ns="$1"
  local job="$2"
  if ! kubectl wait --for=condition=complete "job/${job}" -n "${ns}" --timeout=300s; then
    kubectl describe "job/${job}" -n "${ns}" || true
    kubectl logs -n "${ns}" "job/${job}" || true
    fail "Job ${ns}/${job} failed."
  fi
}

phase_migrations() {
  CURRENT_PHASE="Phase 8 - Migration and seed"
  for ns in tenant-a tenant-b; do
    kubectl delete job ecommerce-db-migrate ecommerce-db-seed -n "${ns}" --ignore-not-found=true >/dev/null
  done

  run_report "Apply migration and seed jobs" kubectl apply -f "${RENDER_DIR}/jobs/"
  wait_job_or_fail tenant-a ecommerce-db-migrate
  wait_job_or_fail tenant-b ecommerce-db-migrate
  wait_job_or_fail tenant-a ecommerce-db-seed
  wait_job_or_fail tenant-b ecommerce-db-seed

  append_report ""
  append_report "## Migration/Seed Jobs"
  append_report ""
  append_report "- tenant-a migrate: complete"
  append_report "- tenant-b migrate: complete"
  append_report "- tenant-a seed: complete"
  append_report "- tenant-b seed: complete"
}

phase_deploy_app() {
  CURRENT_PHASE="Phase 9 - Deploy ecommerce app"
  run_report "Apply ecommerce app manifests" kubectl apply -f "${RENDER_DIR}/apps/"
  run_report "Rollout ecommerce-api tenant-a" kubectl rollout status deployment/ecommerce-api -n tenant-a --timeout=300s
  run_report "Rollout ecommerce-api tenant-b" kubectl rollout status deployment/ecommerce-api -n tenant-b --timeout=300s
  run_report "Rollout ecommerce-web tenant-a" kubectl rollout status deployment/ecommerce-web -n tenant-a --timeout=300s
  run_report "Rollout ecommerce-web tenant-b" kubectl rollout status deployment/ecommerce-web -n tenant-b --timeout=300s
  run_report "Pods tenant-a" kubectl get pods -n tenant-a -o wide
  run_report "Pods tenant-b" kubectl get pods -n tenant-b -o wide
  run_report "Services tenant-a" kubectl get svc -n tenant-a
  run_report "Services tenant-b" kubectl get svc -n tenant-b
}

cluster_curl() {
  local name="$1"
  local url="$2"
  kubectl run "${name}-$(date +%s%N)" -n platform --rm -i --restart=Never --image=curlimages/curl --quiet -- \
    curl -sf "${url}"
}

phase_health_checks() {
  CURRENT_PHASE="Phase 10 - Health readiness metrics checks"
  append_report ""
  append_report "## Health, Ready, Metrics"
  append_report ""
  for ns in tenant-a tenant-b; do
    for path in health ready metrics; do
      local url="http://ecommerce-api.${ns}.svc.cluster.local:3000/${path}"
      if ! cluster_curl "curl-${ns}-${path}" "${url}" > "${TMP_DIR}/${ns}-${path}.out"; then
        kubectl logs -n tenant-a deploy/ecommerce-api --tail=100 || true
        kubectl logs -n tenant-b deploy/ecommerce-api --tail=100 || true
        fail "${ns} /${path} check failed."
      fi
      if [[ "${path}" == "metrics" ]] && ! grep -q "http_requests_total" "${TMP_DIR}/${ns}-${path}.out"; then
        fail "${ns} /metrics did not include http_requests_total."
      fi
      append_report "- ${ns} /${path}: pass"
    done
  done
}

phase_observability() {
  CURRENT_PHASE="Phase 11 - Observability"
  run_report "Helm repo add prometheus-community" helm repo add prometheus-community https://prometheus-community.github.io/helm-charts --force-update
  run_report "Helm repo update" helm repo update
  kubectl apply -f "${ROOT_DIR}/manifests/namespaces/monitoring.yaml" >/dev/null
  local values_file="${TF_DIR}/kube-prometheus-stack-values.yaml"
  if [[ -f "${values_file}" ]]; then
    run_report "Install kube-prometheus-stack" helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack -n monitoring --create-namespace --values "${values_file}"
  else
    run_report "Install kube-prometheus-stack" helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack -n monitoring --create-namespace
  fi
  run_report "Apply ServiceMonitor" kubectl apply -f "${RENDER_DIR}/monitoring/"
  run_report "Monitoring pods" kubectl get pods -n monitoring

  local prom_sts
  prom_sts="$(kubectl -n monitoring get statefulset -o jsonpath='{range .items[?(@.metadata.name=="prometheus-kube-prometheus-stack-prometheus")]}{.metadata.name}{end}' 2>/dev/null || true)"
  if [[ -z "${prom_sts}" ]]; then
    prom_sts="$(kubectl -n monitoring get statefulset -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)"
  fi
  [[ -n "${prom_sts}" ]] || fail "Could not detect Prometheus StatefulSet."
  run_report "Prometheus rollout" kubectl rollout status "statefulset/${prom_sts}" -n monitoring --timeout=300s
}

prometheus_query() {
  local query="$1"
  local url="http://kube-prometheus-stack-prometheus.monitoring.svc.cluster.local:9090/api/v1/query"
  kubectl run "prom-query-$(date +%s%N)" -n platform --rm -i --restart=Never --image=curlimages/curl --quiet -- \
    curl -sfG "${url}" --data-urlencode "query=${query}"
}

phase_prometheus_verify() {
  CURRENT_PHASE="Phase 12 - Prometheus scrape verification"
  for ns in tenant-a tenant-b; do
    for _ in 1 2 3 4 5; do
      cluster_curl "traffic-${ns}" "http://ecommerce-api.${ns}.svc.cluster.local:3000/health" >/dev/null || true
      cluster_curl "traffic-${ns}" "http://ecommerce-api.${ns}.svc.cluster.local:3000/ready" >/dev/null || true
    done
  done

  local passed="no"
  for _ in 1 2 3 4 5 6; do
    sleep 15
    if prometheus_query 'http_requests_total' > "${PROM_QUERY_RESULT}"; then
      if node - "${PROM_QUERY_RESULT}" <<'NODE'
const fs = require('fs');
const data = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const result = data?.data?.result || [];
const ok = data.status === 'success' && result.some((s) => {
  const m = s.metric || {};
  return m.service === 'ecommerce-api' || m.namespace === 'tenant-a' || m.namespace === 'tenant-b';
});
process.exit(ok ? 0 : 1);
NODE
      then
        passed="yes"
        break
      fi
    fi
  done

  [[ "${passed}" == "yes" ]] || fail "Prometheus query http_requests_total did not return ecommerce-api tenant series."
  prometheus_query 'histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m]))' > "${TMP_DIR}/prometheus-p95-query.json" || true

  append_report ""
  append_report "## Prometheus"
  append_report ""
  append_report "- Query \`http_requests_total\`: success with ecommerce-api tenant series"
  append_report "- Query result file: \`${PROM_QUERY_RESULT}\`"
}

phase_ai_payload() {
  CURRENT_PHASE="Phase 13 - AI telemetry payload sample"
  (
    cd "${ROOT_DIR}"
    pnpm tsx scripts/build-ai-telemetry-payload.ts \
      --namespace tenant-a \
      --deployment ecommerce-api \
      --service ecommerce-api \
      --signal_name service_latency_p95 \
      --value 1.8 \
      --correlation_id deploy-check-001 > "${AI_PAYLOAD}"
  )

  node - "${AI_PAYLOAD}" <<'NODE'
const fs = require('fs');
const data = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const item = data.telemetry_window?.[0];
const signals = new Set([
  'service_error_rate',
  'service_latency_p95',
  'container_resource_usage',
  'application_log_event',
  'distributed_trace_error_event',
]);
if (item?.tenant_id !== '6c8b4b2b-4d45-4209-a1b4-4b532d56a31c') process.exit(1);
if (item?.labels?.namespace !== 'tenant-a') process.exit(1);
if (!signals.has(item?.signal_name)) process.exit(1);
NODE

  append_report ""
  append_report "## AI Telemetry Payload"
  append_report ""
  append_report "- Sample path: \`${AI_PAYLOAD}\`"
  append_report "- Tenant and signal enum validation: pass"
}

phase_finalize_report() {
  CURRENT_PHASE="Phase 14 - Deploy report"
  append_report ""
  append_report "## TODO"
  append_report ""
  append_report "- Implement real SigV4 client for AI internal calls if not already provided by platform middleware."
  append_report "- Wire real CDO executor safety gate for cross-tenant deny, blast radius, dry-run, and availability checks."
  append_report "- Run real self-heal actions on Kubernetes for final W12 evidence."
  append_report ""
  append_report "## Result"
  append_report ""
  append_report "Deploy automation completed successfully."
  cp "${REPORT_TMP}" "${REPORT_DOCS}"
  log "Report written to ${REPORT_TMP}"
  log "Sanitized report copied to ${REPORT_DOCS}"
}

main() {
  phase_preflight
  phase_terraform
  phase_kubeconfig
  phase_build_push
  phase_namespaces_rbac
  phase_db_init
  phase_db_secrets
  phase_migrations
  phase_deploy_app
  phase_health_checks
  phase_observability
  phase_prometheus_verify
  phase_ai_payload
  phase_finalize_report
}

main "$@"
