variable "aws_region" {
  description = "AWS region for the sandbox."
  type        = string
  default     = "ap-southeast-1"
}

variable "name" {
  description = "Name prefix for sandbox resources."
  type        = string
  default     = "tf3-cdo02-dev"
}

variable "vpc_cidr" {
  description = "VPC CIDR."
  type        = string
  default     = "10.42.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "Public subnet CIDRs. Public node groups are a cost-saving sandbox trade-off, not production design."
  type        = list(string)
  default     = ["10.42.0.0/20", "10.42.16.0/20"]
}

variable "private_subnet_cidrs" {
  description = "Private subnet CIDRs for RDS."
  type        = list(string)
  default     = ["10.42.128.0/20", "10.42.144.0/20"]
}

variable "kubernetes_version" {
  description = "EKS Kubernetes version."
  type        = string
  default     = "1.30"
}

variable "node_instance_type" {
  description = "Managed node group instance type."
  type        = string
  default     = "t3.small"
}

variable "node_desired_size" {
  type    = number
  default = 2
}

variable "node_min_size" {
  type    = number
  default = 1
}

variable "node_max_size" {
  type    = number
  default = 3
}

variable "rds_initial_db_name" {
  description = "Initial RDS database. Tenant databases are created separately: ecommerce_tenant_a and ecommerce_tenant_b."
  type        = string
  default     = "ecommerce"
}

variable "rds_username" {
  description = "RDS master username."
  type        = string
  default     = "postgres_admin"
}

variable "rds_master_password" {
  description = "RDS master password. Pass through TF_VAR_rds_master_password; never commit it."
  type        = string
  default     = null
  sensitive   = true
}

variable "rds_instance_class" {
  description = "Small RDS instance class for sandbox."
  type        = string
  default     = "db.t4g.micro"
}

variable "rds_allocated_storage" {
  description = "RDS allocated storage in GB."
  type        = number
  default     = 20
}

variable "audit_object_lock_enable" {
  description = "Enable S3 Object Lock at bucket creation time for audit retention."
  type        = bool
  default     = true
}
