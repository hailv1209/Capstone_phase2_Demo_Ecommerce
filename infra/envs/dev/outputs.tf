output "vpc_id" {
  value = module.vpc.vpc_id
}

output "eks_cluster_name" {
  value = module.eks.cluster_name
}

output "ecommerce_api_ecr_repository_url" {
  value = module.ecr.repository_urls["tf3-cdo02/ecommerce-api"]
}

output "ecommerce_web_ecr_repository_url" {
  value = module.ecr.repository_urls["tf3-cdo02/ecommerce-web"]
}

output "rds_endpoint" {
  value = module.rds.endpoint
}

output "rds_port" {
  value = module.rds.port
}

output "rds_database_name" {
  value = module.rds.db_name
}

output "audit_bucket_name" {
  value = module.audit.bucket_name
}

output "idempotency_table_name" {
  value = module.idempotency.table_name
}
