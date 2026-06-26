# TF3 CDO-02 EKS Sandbox Infrastructure

Terraform provisions the AWS sandbox used by the CDO-02 self-heal demo:

- VPC and subnets for EKS and private RDS.
- EKS cluster and small managed node group.
- ECR repositories for `ecommerce-api` and `ecommerce-web`.
- Private RDS PostgreSQL for `ecommerce_tenant_a` and `ecommerce_tenant_b` databases.
- S3 audit bucket with encryption/versioning/public access block.
- DynamoDB idempotency lock table.
- Observability Helm values for `kube-prometheus-stack`.

This is a dev/sandbox stack. It is intentionally smaller than production and uses settings such as `skip_final_snapshot = true` for RDS so capstone cleanup is simple.

## Commands

```bash
cd infra/envs/dev
terraform init
terraform fmt -recursive
terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

Do not commit `.tfstate`, `.tfstate.backup`, `.terraform/`, or real `.tfvars` files. If Terraform generates the RDS password, that password can still be stored in Terraform state, so keep state in a secure remote backend and never commit it.

## Remote Backend

`envs/dev/backend.tf.example` contains an S3 backend example. Copy it to `backend.tf` only after the backend bucket and lock table exist.

## EKS Kubeconfig

```bash
aws eks update-kubeconfig --region <region> --name <cluster_name>
```

Get the cluster name:

```bash
terraform output eks_cluster_name
```

## ECR Outputs

```bash
terraform output ecommerce_api_ecr_repository_url
terraform output ecommerce_web_ecr_repository_url
```

Use those URLs with `../../scripts/ecr-build-push.sh` from the repository root.

## RDS Endpoint

```bash
terraform output rds_endpoint
terraform output rds_port
```

Create the tenant databases on the RDS instance:

```sql
CREATE DATABASE ecommerce_tenant_a;
CREATE DATABASE ecommerce_tenant_b;
```

Then create Kubernetes Secrets from placeholders in `manifests/secrets/`.

```bash
kubectl create namespace tenant-a --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace tenant-b --dry-run=client -o yaml | kubectl apply -f -
kubectl -n tenant-a create secret generic ecommerce-db \
  --from-literal=DATABASE_URL='postgresql://ecommerce_app:<password>@<rds-endpoint>:5432/ecommerce_tenant_a'
kubectl -n tenant-b create secret generic ecommerce-db \
  --from-literal=DATABASE_URL='postgresql://ecommerce_app:<password>@<rds-endpoint>:5432/ecommerce_tenant_b'
```

## Apply Manifests

```bash
kubectl apply -f ../../manifests/namespaces/
kubectl apply -f ../../manifests/rbac/
# Create real ecommerce-db Secrets first; do not apply the placeholder examples unchanged.
kubectl apply -f ../../manifests/jobs/db-migrate-tenant-a.yaml
kubectl apply -f ../../manifests/jobs/db-migrate-tenant-b.yaml
kubectl apply -f ../../manifests/apps/
kubectl apply -f ../../manifests/monitoring/
```

Replace placeholder image names and Secret values before applying in a real AWS account.

## Observability

The `observability` module writes a `kube-prometheus-stack-values.yaml` file for this sandbox. Install after kubeconfig is ready:

```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
kubectl apply -f ../../manifests/namespaces/monitoring.yaml
helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --values kube-prometheus-stack-values.yaml
```

Grafana is not exposed publicly by default. Use port-forward for demo access.

## Security Notes

- PostgreSQL is private and `publicly_accessible = false`.
- AI Engine does not receive kubeconfig and is not granted EKS/Kubernetes API access.
- CDO executor RBAC is namespace-scoped through RoleBindings, not `cluster-admin`.
- IRSA for the CDO executor is a TODO if the executor needs AWS APIs. Keep policies action-scoped and resource-scoped.
