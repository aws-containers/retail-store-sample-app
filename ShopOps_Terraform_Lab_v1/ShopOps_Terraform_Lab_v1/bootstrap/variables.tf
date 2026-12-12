variable "region" {
  description = "AWS region used for the ShopOps Learner Lab."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Short project name used in resource tags."
  type        = string
  default     = "shopops"
}

variable "state_bucket_name" {
  description = "Globally unique, lowercase S3 bucket name for Terraform state."
  type        = string

  validation {
    condition     = length(var.state_bucket_name) >= 3 && length(var.state_bucket_name) <= 63 && can(regex("^[a-z0-9][a-z0-9.-]*[a-z0-9]$", var.state_bucket_name))
    error_message = "state_bucket_name must be a valid S3 bucket name (3-63 lowercase characters)."
  }
}

variable "state_lock_table_name" {
  description = "DynamoDB lock table name retained for compatibility with the project brief."
  type        = string
  default     = "shopops-terraform-locks"
}

variable "create_budget" {
  description = "Create an optional monthly AWS Budget. May be denied in Learner Lab."
  type        = bool
  default     = false
}

variable "budget_email" {
  description = "Email address for budget notifications; required only when create_budget is true."
  type        = string
  default     = ""
}

variable "monthly_budget_usd" {
  description = "Monthly budget limit in USD."
  type        = number
  default     = 10

  validation {
    condition     = var.monthly_budget_usd > 0
    error_message = "monthly_budget_usd must be greater than zero."
  }
}
