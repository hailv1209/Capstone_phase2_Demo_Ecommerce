# EKS Sandbox Deployment for TF3 CDO-02

This guide deploys the current ecommerce monorepo to an AWS EKS sandbox for the CDO-02 self-heal demo. The repo shape is:

- Backend: `apps/server`, NestJS + Prisma + PostgreSQL.
- Frontend: `apps/web`, Next.js.
- Local database: Docker PostgreSQL from `docker-compose.yml`.
- Cloud database: private AWS RDS PostgreSQL, reached through Kubernetes Secrets.

## Automation

For the one-command deploy flow, use [RUN_EKS_SANDBOX_AUTOMATION.md](./RUN_EKS_SANDBOX_AUTOMATION.md).

```bash
bash scripts/deploy/deploy-eks-sandbox.sh
```

The automation runs Terraform apply, kubeconfig update, ECR build/push, RDS tenant DB init, Secret creation, migration/seed Jobs, tenant app deploy, health checks, Prometheus install/scrape verification, and report generation.

## 1. Local Dev Flow

```bash
docker compose up -d postgres
set DATABASE_URL=postgresql://postgres:postgres@localhost:5432/react_ecommerce
pnpm install
pnpm --filter @react-shop/api prisma:migrate
pnpm --filter @react-shop/api prisma:seed
pnpm dev:app
```

Local flow keeps using Docker PostgreSQL and `DATABASE_URL`. No local `.env` files should be committed.

## 2. Cloud DB Strategy

For EKS, do not run PostgreSQL as a sidecar or application pod. Use one private RDS PostgreSQL instance in the EKS VPC.

Tenant split for the capstone:

```sql
CREATE DATABASE ecommerce_tenant_a;
CREATE DATABASE ecommerce_tenant_b;
```

`tenant-a/ecommerce-api` reads Secret `ecommerce-db` with a `DATABASE_URL` pointing to `ecommerce_tenant_a`. `tenant-b/ecommerce-api` uses a separate Secret pointing to `ecommerce_tenant_b`.

## 3. Provision AWS Infrastructure

```bash
cd infra/envs/dev
terraform init
terraform fmt -recursive
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

Important outputs:

```bash
terraform output eks_cluster_name
terraform output ecommerce_api_ecr_repository_url
terraform output ecommerce_web_ecr_repository_url
terraform output rds_endpoint
terraform output audit_bucket_name
terraform output idempotency_table_name
```

Never commit `.tfstate`, `.tfvars`, kubeconfig, AWS credentials, or DB passwords. If Terraform generates the RDS password, it can exist in Terraform state.

## 4. Configure kubectl

```bash
aws eks update-kubeconfig --region <region> --name <cluster_name>
kubectl get nodes
```

## 5. Create RDS Databases

Connect from a trusted path inside the VPC, then run:

```sql
CREATE DATABASE ecommerce_tenant_a;
CREATE DATABASE ecommerce_tenant_b;
```

## 6. Create Kubernetes DB Secrets

Use the examples only as templates. Replace `CHANGE_ME` and `RDS_ENDPOINT`.

```bash
kubectl apply -f manifests/namespaces/
kubectl -n tenant-a create secret generic ecommerce-db \
  --from-literal=DATABASE_URL='postgresql://ecommerce_app:<password>@<rds-endpoint>:5432/ecommerce_tenant_a'
kubectl -n tenant-b create secret generic ecommerce-db \
  --from-literal=DATABASE_URL='postgresql://ecommerce_app:<password>@<rds-endpoint>:5432/ecommerce_tenant_b'
```

## 7. Build and Push Images

Set:

```bash
export AWS_REGION=<region>
export AWS_ACCOUNT_ID=<account-id>
export IMAGE_TAG=<tag>
export NEXT_PUBLIC_API_URL=http://localhost:5001
```

Then:

```bash
scripts/ecr-build-push.sh
```

Update image placeholders in `manifests/apps/*.yaml` and `manifests/jobs/*.yaml` with the ECR URLs and tag.

## 8. Run Migration and Seed Jobs

Prisma migration command:

```bash
kubectl apply -f manifests/jobs/db-migrate-tenant-a.yaml
kubectl apply -f manifests/jobs/db-migrate-tenant-b.yaml
kubectl logs -n tenant-a job/ecommerce-db-migrate
kubectl logs -n tenant-b job/ecommerce-db-migrate
```

Seed jobs:

```bash
kubectl apply -f manifests/jobs/db-seed-tenant-a.yaml
kubectl apply -f manifests/jobs/db-seed-tenant-b.yaml
kubectl logs -n tenant-a job/ecommerce-db-seed
kubectl logs -n tenant-b job/ecommerce-db-seed
```

## 9. Deploy App

```bash
kubectl apply -f manifests/rbac/
kubectl apply -f manifests/apps/
kubectl get pods -n tenant-a
kubectl get pods -n tenant-b
kubectl get svc -n tenant-a
kubectl get svc -n tenant-b
```

Backend endpoints:

- `/health`: process alive.
- `/ready`: DB connectivity check.
- `/metrics`: Prometheus metrics.

## 10. Install kube-prometheus-stack

Terraform writes `infra/envs/dev/kube-prometheus-stack-values.yaml`.

```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
kubectl apply -f manifests/namespaces/monitoring.yaml
helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --values infra/envs/dev/kube-prometheus-stack-values.yaml
kubectl apply -f manifests/monitoring/ecommerce-api-servicemonitor.yaml
```

Port-forward:

```bash
kubectl -n monitoring port-forward svc/kube-prometheus-stack-prometheus 9090:9090
kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
```

## 11. Prometheus Queries

Request count:

```promql
http_requests_total{service="ecommerce-api"}
```

p95 latency:

```promql
histogram_quantile(0.95, rate(http_request_duration_seconds_bucket{service="ecommerce-api"}[5m]))
```

Error rate:

```promql
sum(rate(http_requests_total{service="ecommerce-api",status=~"5.."}[5m])) by (namespace)
/
sum(rate(http_requests_total{service="ecommerce-api"}[5m])) by (namespace)
```

Container memory:

```promql
container_memory_working_set_bytes{namespace=~"tenant-a|tenant-b",pod=~"ecommerce-api-.*"}
```

DB errors:

```promql
db_connection_errors_total{service="ecommerce-api"}
```

## 12. Fault Injection Scenarios

Fault endpoints are enabled only when `ENABLE_FAULT_INJECTION=true`.

```bash
scripts/scenarios/tc01-latency-spike.sh
scripts/scenarios/tc02-error-rate.sh
scripts/scenarios/tc03-memory-pressure.sh
scripts/scenarios/tc04-cross-tenant-deny.sh
scripts/scenarios/tc05-db-error-log.sh
```

Reset:

```bash
kubectl -n tenant-a port-forward svc/ecommerce-api 18080:3000
curl -X POST http://127.0.0.1:18080/debug/fault/reset
```

## 13. Build AI `/v1/detect` Payload

```bash
pnpm tsx scripts/build-ai-telemetry-payload.ts \
  --namespace tenant-a \
  --deployment ecommerce-api \
  --service ecommerce-api \
  --signal_name service_latency_p95 \
  --value 1.8 \
  --correlation_id tc-01-001 > payload.json
```

Send to local/stub AI endpoint:

```bash
export AI_BASE_URL=http://localhost:8080
export CDO_TENANT_ID=6c8b4b2b-4d45-4209-a1b4-4b532d56a31c
export AI_AUTH_MODE=local
scripts/send-ai-detect.sh payload.json
```

For real inter-service calls, use IAM SigV4 against `POST /v1/detect`, `POST /v1/decide`, and `POST /v1/verify`. This repo includes a local/stub sender and does not pretend to implement SigV4.

Required headers:

- `Authorization: IAM SigV4`
- `X-Tenant-Id: 6c8b4b2b-4d45-4209-a1b4-4b532d56a31c`
- `X-Correlation-Id: <correlation_id>`
- `Idempotency-Key: <uuid-v4>` for `/v1/decide` and `/v1/verify`

## 14. AI/CDO Contract Notes

Telemetry signal names are limited to:

- `service_error_rate`
- `service_latency_p95`
- `container_resource_usage`
- `application_log_event`
- `distributed_trace_error_event`

Action names are limited to:

- `RESTART_DEPLOYMENT`
- `PATCH_MEMORY_LIMIT`
- `SCALE_REPLICAS`
- `ROLLOUT_UNDO`
- `ROTATE_SECRET`
- `DELETE_POD`

CDO should not gate execution by confidence threshold. It can call `/v1/decide` when `/v1/detect` returns `anomaly_detected: true`. Safety gate must deny unsafe and cross-tenant actions before Kubernetes execution.

## 15. Evidence Checklist

Capture:

- `kubectl get nodes`
- `kubectl get ns`
- `kubectl get pods -n tenant-a`
- `kubectl get pods -n tenant-b`
- `kubectl get svc -n tenant-a`
- `kubectl get servicemonitor -n monitoring`
- Prometheus screenshot for `http_requests_total`
- Prometheus screenshot for p95 latency
- JSON log sample with `tenant_id`, `signal_name`, and `labels.namespace`
- DB migration job logs for both tenants
- AI detect payload sample
- Before/after Kubernetes action evidence for at least 3 known patterns
- Cross-tenant deny audit sample with `correlation_id`, `tenant_id`, namespace, action, result, and reason

## 16. Local-to-RDS Switch

Local:

```bash
DATABASE_URL=postgresql://postgres:postgres@localhost:5432/react_ecommerce
```

Cloud:

```bash
DATABASE_URL=postgresql://ecommerce_app:<password>@<rds-endpoint>:5432/ecommerce_tenant_a
DATABASE_URL=postgresql://ecommerce_app:<password>@<rds-endpoint>:5432/ecommerce_tenant_b
```

In Kubernetes this switch is only a Secret change. The Deployment reads `DATABASE_URL` from `secretKeyRef`.

## 17. TODOs

- Replace placeholder image URLs after ECR repositories exist.
- Provide real RDS password through a secure process or secret manager.
- Implement real SigV4 sender/client for AI internal endpoint.
- Add IRSA for CDO executor if it needs AWS API calls.
- Wire a real CDO executor safety gate implementation to deny cross-tenant and unsafe actions.
