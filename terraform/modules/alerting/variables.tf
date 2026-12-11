variable "asg_name" {
  type        = string
  description = "Auto Scaling group of the EKS managed node group"
}

variable "lab_role_arn" {
  type = string
}

variable "incidents_table_name" {
  type = string
}

variable "incident_bucket_name" {
  type = string
}
