variable "region" {
  type        = string
  description = "AWS region for ShopOps lab resources"
  default     = "us-east-1"
}

variable "cluster_name" {
  type        = string
  description = "EKS cluster name"
  default     = "eks-shopops"
}

variable "kubernetes_version" {
  type        = string
  description = "Newest STANDARD_SUPPORT EKS Kubernetes version"
  default     = "1.37"
}

variable "az_names" {
  type        = list(string)
  description = "Explicit Availability Zones excluding us-east-1e"
  default     = ["us-east-1a", "us-east-1b"]
}

variable "tags" {
  type        = map(string)
  description = "Additional tags merged onto default provider tags"
  default     = {}
}
