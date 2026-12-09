data "aws_caller_identity" "current" {}

locals {
  lab_role_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/LabRole"
}

data "archive_file" "cart_cleanup_zip" {
  type        = "zip"
  source_file = "${path.module}/../lambda/cart_cleanup/handler.py"
  output_path = "${path.module}/.terraform/cart_cleanup.zip"
}

data "archive_file" "order_notifier_zip" {
  type        = "zip"
  source_file = "${path.module}/../lambda/order_notifier/handler.py"
  output_path = "${path.module}/.terraform/order_notifier.zip"
}

resource "aws_lambda_function" "cart_cleanup" {
  function_name    = "shopops-cart-cleanup"
  role             = local.lab_role_arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.12"
  filename         = data.archive_file.cart_cleanup_zip.output_path
  source_code_hash = data.archive_file.cart_cleanup_zip.output_base64sha256
  timeout          = 30
  memory_size      = 128

  environment {
    variables = {
      CARTS_TABLE_NAME = "shopops-carts"
      CART_TTL_SECONDS = "86400"
    }
  }

  tags = {
    Project     = "ShopOps"
    Environment = "learner-lab"
    Task        = "TASK-08"
  }
}

resource "aws_cloudwatch_event_rule" "cart_cleanup_schedule" {
  name                = "shopops-cart-cleanup-daily"
  description         = "Trigger shopops-cart-cleanup Lambda once per day"
  schedule_expression = "rate(1 day)"
}

resource "aws_cloudwatch_event_target" "cart_cleanup_target" {
  rule      = aws_cloudwatch_event_rule.cart_cleanup_schedule.name
  target_id = "ShopOpsCartCleanupLambda"
  arn       = aws_lambda_function.cart_cleanup.arn
}

resource "aws_lambda_permission" "allow_eventbridge_cart_cleanup" {
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.cart_cleanup.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.cart_cleanup_schedule.arn
}

resource "aws_lambda_function" "order_notifier" {
  function_name    = "shopops-order-notifier"
  role             = local.lab_role_arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.12"
  filename         = data.archive_file.order_notifier_zip.output_path
  source_code_hash = data.archive_file.order_notifier_zip.output_base64sha256
  timeout          = 15
  memory_size      = 128

  environment {
    variables = {
      ENVIRONMENT = "learner-lab"
    }
  }

  tags = {
    Project     = "ShopOps"
    Environment = "learner-lab"
    Task        = "TASK-08"
  }
}

resource "aws_lambda_function_url" "order_notifier_url" {
  function_name      = aws_lambda_function.order_notifier.function_name
  authorization_type = "NONE"
}

output "order_notifier_function_url" {
  description = "Public HTTP endpoint for the ShopOps order notifier Lambda"
  value       = aws_lambda_function_url.order_notifier_url.function_url
}
