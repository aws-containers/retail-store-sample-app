variable "cluster_name" {
  type = string
}

variable "kubernetes_version" {
  type = string
}

variable "lab_role_arn" {
  type = string
}

variable "public_subnet_ids" {
  type = list(string)
}

variable "admin_principal_arn" { type = string }