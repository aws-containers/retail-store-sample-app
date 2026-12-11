# S2-M06: managed data stores. Names come from docs/conventions.md.
data "aws_caller_identity" "current" {}

locals {
  incident_bucket = "shopops-incidents-${data.aws_caller_identity.current.account_id}"
}

resource "aws_dynamodb_table" "carts" {
  name         = "shopops-carts"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  attribute {
    name = "customerId"
    type = "S"
  }

  global_secondary_index {
    name            = "idx_global_customerId"
    hash_key        = "customerId"
    range_key       = "id"
    projection_type = "ALL"
  }

  tags = var.tags
}

resource "aws_dynamodb_table" "incidents" {
  name         = "shopops-incidents"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }

  tags = var.tags
}

# The incident bucket is created through the AWS CLI instead of aws_s3_bucket.
# Reason: provider 5.x reads s3:GetBucketObjectLockConfiguration after creating
# a bucket, and the Learner Lab SCP explicitly denies it (AccessDenied), so
# aws_s3_bucket always fails. The CLI calls below are idempotent, block public
# access, and the destroy step empties then deletes the bucket (force_destroy).
resource "terraform_data" "incident_bucket" {
  input = local.incident_bucket

  provisioner "local-exec" {
    command = <<-EOT
      aws s3api head-bucket --bucket ${self.input} 2>/dev/null || \
        aws s3api create-bucket --bucket ${self.input} --region us-east-1
      aws s3api put-public-access-block --bucket ${self.input} \
        --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
      aws s3api put-bucket-tagging --bucket ${self.input} \
        --tagging 'TagSet=[{Key=Project,Value=shopops}]'
    EOT
  }

  provisioner "local-exec" {
    when    = destroy
    command = "aws s3 rb s3://${self.input} --force || true"
  }
}