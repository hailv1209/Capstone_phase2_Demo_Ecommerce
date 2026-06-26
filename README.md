# React Ecommerce Boilerplate — Capstone TF3

> E-commerce boilerplate cho nghiên cứu **Self-Heal Engine**. Deploy lên **AWS EKS**, giám sát với **Prometheus + Grafana**, rồi dùng dữ liệu metrics/logs để xây solutions tự phục hồi.

---

## Capstone TF3 — Research Goals

1. **Host demo lên EKS** (AWS Elastic Kubernetes Service)
2. **Giam sat voi Prometheus + Grafana** — xem log, metrics, alert
3. **Build Self-Heal Engine** — tu dong phat hien va khoi phuc loi

Infrastructure as Code: `infra/` (Terraform) · Manifests: `manifests/` (Kubernetes YAML)

---

## Tech Stack

| Layer | Stack |
|---|---|
| Frontend | Next.js 15, React 19, Tailwind v4 |
| Backend | NestJS, Prisma 7, PostgreSQL |
| SDK | `@react-shop/sdk` — Axios + React Query |
| Design System | `@react-shop/design-system` — 30+ components |
| IaC | Terraform (`infra/`) |
| K8s | EKS manifests (`manifests/`) |
| Monitoring | Prometheus, Grafana |
| AWS | EKS, RDS (PostgreSQL), ECR |

---

## Project Structure

```
react-ecommerce/
├── apps/
│   ├── web/          # Next.js storefront (port 3500)
│   ├── server/       # NestJS REST API (port 5001)
│   └── storybook/    # Component docs (port 6006)
├── packages/
│   ├── design-system/
│   └── sdk/
├── infra/            # Terraform (VPC, EKS, RDS, ECR, monitoring)
├── manifests/        # Kubernetes YAML (deployments, services, RBAC)
└── scripts/          # Deploy scripts + chaos test scenarios
```

---

## Run Locally

### Prerequisites
- **Node.js 18+**
- **pnpm 8+** (`npm i -g pnpm`)
- **Docker** (PostgreSQL container)

### 1. Clone & install

```bash
git clone https://github.com/your-username/react-ecommerce.git
cd react-ecommerce
pnpm install
```

### 2. Start PostgreSQL

```bash
docker compose up -d
```

### 3. Configure environment

```bash
cp apps/server/.env.example apps/server/.env
```

`.env` defaults work out-of-the-box with Docker Compose:

```env
PORT=5001
NODE_ENV=development
SECRET=dev-secret-change-in-production
DATABASE_URL=postgresql://postgres:postgres@localhost:5432/react_ecommerce
```

### 4. Migrate & seed

```bash
pnpm --filter @react-shop/api prisma:migrate
pnpm --filter @react-shop/api prisma:seed
```

### 5. Start

```bash
pnpm dev:app
```

| Service | URL |
|---|---|
| Storefront | http://localhost:3500 |
| Admin panel | http://localhost:3500/admin |
| REST API | http://localhost:5001/api |
| Storybook | http://localhost:6006 |

### Default Accounts

| Role | Email | Password |
|---|---|---|
| Admin | `admin@ecommerce.com` | `admin123` |
| Customer | `customer@example.com` | `customer123` |

---

## Deploy lên AWS EKS

### 1. Configure AWS credentials

```bash
aws configure
```

### 2. Apply Terraform

```bash
cd infra/envs/dev
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your values
terraform init
terraform plan
terraform apply
```

### 3. Push Docker images lên ECR

```bash
./scripts/ecr-build-push.sh
```

### 4. Deploy Kubernetes manifests

```bash
./scripts/deploy/render-manifests.sh | kubectl apply -f -
kubectl get all -n platform
```

### 5. Monitoring (Prometheus + Grafana)

```bash
kubectl port-forward svc/prometheus-server 9090:80      # Prometheus
kubectl port-forward svc/grafana 3000:3000              # Grafana (admin/admin)
```

### Chaos Test Scenarios

```bash
./scripts/scenarios/tc01-latency-spike.sh    # Latency spike
./scripts/scenarios/tc02-error-rate.sh        # Error rate increase
./scripts/scenarios/tc03-memory-pressure.sh   # Memory pressure
./scripts/scenarios/tc04-cross-tenant-deny.sh  # Cross-tenant deny
./scripts/scenarios/tc05-db-error-log.sh       # DB error logging
```

---

## White-Label

Edit `apps/web/config/branding.ts` + `apps/web/app/brand.css` de re-theme toan bo store khong can thay doi component.

---

## License

MIT
