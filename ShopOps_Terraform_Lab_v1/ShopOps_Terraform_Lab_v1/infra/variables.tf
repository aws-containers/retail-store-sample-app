variable "region" {
  description = "AWS region for all ShopOps resources."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name used for resource naming and tags."
  type        = string
  default     = "shopops"
}

variable "environment" {
  description = "Environment label."
  type        = string
  default     = "lab"
}

variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
  default     = "shopops-eks"
}

variable "kubernetes_version" {
  description = "EKS Kubernetes version. Change only to a version offered in the selected region."
  type        = string
  default     = "1.36"
}

variable "cluster_role_arn" {
  description = "ARN of an existing IAM role trusted by eks.amazonaws.com. Terraform will not create or modify this role."
  type        = string

  validation {
    condition     = can(regex("^arn:[^:]+:iam::[0-9]{12}:role/.+$", var.cluster_role_arn))
    error_message = "cluster_role_arn must be a complete IAM role ARN."
  }
}

variable "node_role_arn" {
  description = "ARN of an existing IAM role trusted by ec2.amazonaws.com and containing the EKS node policies."
  type        = string

  validation {
    condition     = can(regex("^arn:[^:]+:iam::[0-9]{12}:role/.+$", var.node_role_arn))
    error_message = "node_role_arn must be a complete IAM role ARN."
  }
}

variable "ebs_csi_role_arn" {
  description = "Optional pre-existing IRSA role for aws-ebs-csi-driver. If empty, the add-on uses the node role and that role must already have EBS CSI permissions."
  type        = string
  default     = ""

  validation {
    condition     = var.ebs_csi_role_arn == "" || can(regex("^arn:[^:]+:iam::[0-9]{12}:role/.+$", var.ebs_csi_role_arn))
    error_message = "ebs_csi_role_arn must be empty or a complete IAM role ARN."
  }
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "Public IPv4 CIDR ranges allowed to reach the Kubernetes API. Use your workstation's public IP as x.x.x.x/32."
  type        = list(string)

  validation {
    condition     = length(var.cluster_endpoint_public_access_cidrs) > 0 && !contains(var.cluster_endpoint_public_access_cidrs, "0.0.0.0/0")
    error_message = "Provide at least one restricted CIDR and do not use 0.0.0.0/0."
  }
}

variable "vpc_cidr" {
  description = "CIDR range for the ShopOps VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "node_instance_type" {
  description = "EC2 instance type for the EKS managed node group."
  type        = string
  default     = "t3.medium"
}

variable "cart_table_name" {
  description = "DynamoDB table name expected by the Cart service."
  type        = string
  default     = "Items"
}

variable "ecr_repository_names" {
  description = "ECR repositories for the five ShopOps microservices."
  type        = set(string)
  default = [
    "retail-ui",
    "retail-catalog",
    "retail-cart",
    "retail-orders",
    "retail-checkout"
  ]
}

variable "tags" {
  description = "Extra tags applied to supported resources."
  type        = map(string)
  default     = {}
}

variable "recovery_node_role_arn" {
  description = "Existing IAM role for the replacement EKS managed node group."
  type        = string

  validation {
    condition     = can(regex("^arn:[^:]+:iam::[0-9]{12}:role/.+$", var.recovery_node_role_arn))
    error_message = "recovery_node_role_arn must be a complete IAM role ARN."
  }
}