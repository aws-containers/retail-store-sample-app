variable "cluster_name" {
  type = string
}

variable "az_names" {
  type = list(string)

  validation {
    condition     = length(var.az_names) >= 2
    error_message = "EKS needs subnets in at least 2 AZs."
  }
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  type    = list(string)
  default = ["10.0.1.0/24", "10.0.2.0/24"]
}