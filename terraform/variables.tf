variable "aws_region" {
  description = "AWS region containing the Learner Lab stack and remote-state resources."
  type        = string
}

variable "eks_version" {
  description = "Supported Kubernetes minor version for the new ShopOps cluster."
  type        = string
  default     = "1.35"
}

variable "lab_role_name" {
  description = "Existing Learner Lab IAM role used for the EKS cluster, worker nodes, and EBS CSI add-on."
  type        = string
  default     = "LabRole"
}

variable "eks_api_public_access_cidrs" {
  description = "Trusted IPv4 CIDRs permitted to reach the EKS public API endpoint."
  type        = list(string)

  validation {
    condition     = length(var.eks_api_public_access_cidrs) > 0 && alltrue([for cidr in var.eks_api_public_access_cidrs : try(cidrnetmask(cidr) != "0.0.0.0", false)])
    error_message = "Provide valid IPv4 CIDRs for the EKS public API endpoint; 0.0.0.0/0 is not allowed."
  }
}
