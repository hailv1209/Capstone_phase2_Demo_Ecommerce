# Run EKS Sandbox Automation

This repo includes a one-command deploy flow for the TF3 CDO-02 ecommerce sandbox. It provisions AWS infrastructure, builds images, deploys both tenants, verifies health/readiness/metrics, verifies Prometheus scrape, and writes a deploy report.

## Prerequisites

Install and configure:

- AWS CLI with credentials for the target account.
- Docker running locally.
- Terraform.
- kubectl.
- Helm.
- pnpm.
- Node.js.
- curl.

Your AWS identity needs permissions to create and manage VPC, EKS, ECR, RDS, S3, DynamoDB, IAM roles/policy attachments used by EKS, and related networking resources.

## Environment

Set these values before running:

```bash
export AWS_REGION=us-east-1
export AWS_ACCOUNT_ID=<account-id>
export IMAGE_TAG=v0.1.0
export CONFIRM_AWS_DEPLOY=yes

export RDS_MASTER_USERNAME=postgres_admin
export RDS_MASTER_PASSWORD=<master-password>
export DB_APP_USERNAME=ecommerce_app
export DB_APP_PASSWORD=<app-password>
```

`RDS_MASTER_PASSWORD` is passed to Terraform through `TF_VAR_rds_master_password` by the deploy script. It is not printed in the report, but Terraform-managed passwords can still be stored in Terraform state. Do not commit `.tfstate`, `.tfvars`, `.terraform/`, kubeconfig, or real Secret YAML.

If your team later moves RDS credentials into AWS Secrets Manager, update `scripts/deploy/deploy-eks-sandbox.sh` Phase 6 to read the secret instead of requiring password env vars.

Optional:

```bash
export NEXT_PUBLIC_API_URL=http://ecommerce-api.tenant-a.svc.cluster.local:3000
export KEEP_DB_INIT_JOB=yes
```

## One Command Deploy

```bash
bash scripts/deploy/deploy-eks-sandbox.sh
```

Or:

```bash
pnpm deploy:eks:sandbox
```

PowerShell wrapper:

```powershell
.\scripts\deploy\deploy-eks-sandbox.ps1
```

The PowerShell wrapper calls Git Bash if available, otherwise WSL.

## What The Script Does

1. Checks required tools and environment variables.
2. Blocks deploy unless `CONFIRM_AWS_DEPLOY=yes`.
3. Runs Terraform init/fmt/validate/plan/apply in `infra/envs/dev`.
4. Saves Terraform outputs to `.tmp/deploy/terraform-outputs.json`.
5. Updates kubeconfig for the EKS cluster.
6. Builds and pushes backend/frontend images to ECR.
7. Renders manifests into `.tmp/deploy/rendered-manifests/`.
8. Applies namespaces and CDO executor RBAC.
9. Runs a temporary `postgres:16-alpine` Job from namespace `platform` to initialize:
   - `ecommerce_tenant_a`
   - `ecommerce_tenant_b`
   - app user grants
10. Creates real `DATABASE_URL` Secrets in `tenant-a` and `tenant-b`.
11. Runs Prisma migration and seed Jobs.
12. Deploys ecommerce API and web workloads to both tenants.
13. Checks `/health`, `/ready`, and `/metrics`.
14. Installs or upgrades `kube-prometheus-stack`.
15. Applies the ecommerce API ServiceMonitor.
16. Verifies Prometheus can query `http_requests_total` for ecommerce tenant metrics.
17. Creates `.tmp/deploy/ai-telemetry-sample.json`.
18. Writes `.tmp/deploy/DEPLOY_REPORT.md` and copies a sanitized report to `docs/LAST_EKS_DEPLOY_REPORT.md`.

## Check After Deploy

```bash
kubectl get nodes
kubectl get ns
kubectl get pods -n tenant-a
kubectl get pods -n tenant-b
kubectl get pods -n monitoring
kubectl get servicemonitor -n monitoring
```

Check report:

```bash
cat .tmp/deploy/DEPLOY_REPORT.md
cat docs/LAST_EKS_DEPLOY_REPORT.md
```

## Open Prometheus And Grafana

```bash
kubectl port-forward -n monitoring svc/kube-prometheus-stack-prometheus 9090:9090
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80
```

## Prometheus Queries

```promql
http_requests_total
```

```promql
histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m]))
```

Useful tenant filter:

```promql
http_requests_total{service="ecommerce-api",namespace=~"tenant-a|tenant-b"}
```

## Retry

Fix the reported phase error, then rerun:

```bash
bash scripts/deploy/deploy-eks-sandbox.sh
```

The migration/seed Jobs are deleted and recreated by the script so reruns can execute them again. Database creation is idempotent and does not drop tenant databases.

## Cleanup

Cleanup is not automatic. Only run this when you intentionally want to delete AWS resources:

```bash
cd infra/envs/dev
terraform destroy
```

`terraform destroy` deletes sandbox AWS resources and can remove the EKS cluster, RDS instance, audit bucket resources, and idempotency table. Confirm with the team before using it.

## Known TODOs

- Add real SigV4 request signing for AI `/v1/detect`, `/v1/decide`, and `/v1/verify` if this is not handled by platform middleware.
- Wire the real CDO executor safety gate for namespace matching, dry-run, min replicas/availability, and blast-radius checks.
- Run real Kubernetes self-heal actions for final evidence after the sandbox deploy is healthy.
