data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  common_tags = {
    Project     = "tf3-cdo02"
    Environment = "dev"
    Owner       = "CDO-02"
    Application = "self-heal-engine"
  }

  azs = slice(data.aws_availability_zones.available.names, 0, 2)
}

module "vpc" {
  source = "../../modules/vpc"

  name                 = var.name
  vpc_cidr             = var.vpc_cidr
  availability_zones   = local.azs
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  tags                 = local.common_tags
}

module "eks" {
  source = "../../modules/eks"

  name               = var.name
  kubernetes_version = var.kubernetes_version
  subnet_ids         = module.vpc.public_subnet_ids
  node_instance_types = [
    var.node_instance_type,
  ]
  node_desired_size = var.node_desired_size
  node_min_size     = var.node_min_size
  node_max_size     = var.node_max_size
  tags              = local.common_tags
}

module "ecr" {
  source = "../../modules/ecr"

  repository_names = [
    "tf3-cdo02/ecommerce-api",
    "tf3-cdo02/ecommerce-web",
  ]
  tags = local.common_tags
}

module "rds" {
  source = "../../modules/rds"

  name                = var.name
  vpc_id              = module.vpc.vpc_id
  private_subnet_ids  = module.vpc.private_subnet_ids
  allowed_cidr_blocks = [var.vpc_cidr]
  db_name             = var.rds_initial_db_name
  username            = var.rds_username
  master_password     = var.rds_master_password
  instance_class      = var.rds_instance_class
  allocated_storage   = var.rds_allocated_storage
  tags                = merge(local.common_tags, { Component = "database" })
}

module "audit" {
  source = "../../modules/audit"

  name               = var.name
  object_lock_enable = var.audit_object_lock_enable
  tags               = local.common_tags
}

module "idempotency" {
  source = "../../modules/idempotency"

  name = var.name
  tags = local.common_tags
}

module "observability" {
  source = "../../modules/observability"

  output_path = "${path.module}/kube-prometheus-stack-values.yaml"
}
