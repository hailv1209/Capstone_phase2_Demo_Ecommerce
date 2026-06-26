variable "name" {
  type = string
}

variable "object_lock_enable" {
  type    = bool
  default = true
}

variable "tags" {
  type    = map(string)
  default = {}
}
