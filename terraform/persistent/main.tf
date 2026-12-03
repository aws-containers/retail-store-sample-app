data "aws_caller_identity" "me" {}

data "aws_iam_role" "lab" {
  name = "LabRole"
}

locals {
  services = ["ui", "catalog", "cart", "orders", "checkout"]
  bucket   = "shopops-reports-${data.aws_caller_identity.me.account_id}"
}

# 5 image repositories (one per service)
resource "aws_ecr_repository" "svc" {
  for_each = toset(local.services)

  name                 = "shopops-${each.key}"
  image_tag_mutability = "MUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

# Shopping cart table. CHECK src/cart/README.md: keep the index only if the cart uses it.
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
    projection_type = "ALL"
  }
}

# Incidents table written by the Lambda
resource "aws_dynamodb_table" "incidents" {
  name         = "shopops-incidents"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }
}

# Private, encrypted bucket for JSON incident reports
resource "aws_s3_bucket" "reports" {
  bucket        = local.bucket
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "reports" {
  bucket                  = aws_s3_bucket.reports.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "reports" {
  bucket = aws_s3_bucket.reports.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Topic that CloudWatch alarms publish to
resource "aws_sns_topic" "alerts" {
  name = "shopops-alerts"
}

# Lambda: code comes from lambda/handler.py (block 0.7)
data "archive_file" "lambda" {
  type        = "zip"
  source_file = "${path.module}/../../lambda/handler.py"
  output_path = "${path.module}/lambda.zip"
}

resource "aws_lambda_function" "incident" {
  function_name    = "shopops-incident-handler"
  role             = data.aws_iam_role.lab.arn
  runtime          = "python3.12"
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256
  timeout          = 15

  environment {
    variables = {
      INCIDENTS_TABLE = aws_dynamodb_table.incidents.name
      REPORT_BUCKET   = aws_s3_bucket.reports.bucket
    }
  }
}

resource "aws_lambda_permission" "from_sns" {
  statement_id  = "AllowSNS"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.incident.function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.alerts.arn
}

resource "aws_sns_topic_subscription" "lambda" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.incident.arn
}