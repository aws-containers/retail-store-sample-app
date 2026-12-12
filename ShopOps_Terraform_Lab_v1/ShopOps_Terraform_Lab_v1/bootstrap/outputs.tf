output "state_bucket_name" {
  description = "S3 bucket name for the Terraform remote state."
  value       = aws_s3_bucket.terraform_state.bucket
}

output "state_lock_table_name" {
  description = "DynamoDB table name used by the backend's compatibility lock setting."
  value       = aws_dynamodb_table.terraform_locks.name
}

output "backend_configuration_example" {
  description = "Values to copy into infra/backend.hcl."
  value       = "bucket=${aws_s3_bucket.terraform_state.bucket}; key=shopops/infra/terraform.tfstate; region=${var.region}; dynamodb_table=${aws_dynamodb_table.terraform_locks.name}; use_lockfile=true"
}
