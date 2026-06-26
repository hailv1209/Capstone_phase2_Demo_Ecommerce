variable "name" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "allowed_cidr_blocks" {
  type = list(string)
}

variable "db_name" {
  type = string
}

variable "username" {
  type = string
}

variable "master_password" {
  type      = string
  default   = null
  sensitive = true
}

variable "instance_class" {
  type = string
}

variable "allocated_storage" {
  type = number
}

variable "tags" {
  type    = map(string)
  default = {}
}
