# S6-M02: incident handler subscribed to the alerts topic.

data "archive_file" "handler" {
  type        = "zip"
  source_file = "${path.module}/../../../lambda/handler.py"
  output_path = "${path.root}/.terraform/incident-handler.zip"
}

# Managed here so that `make down` removes the logs too
resource "aws_cloudwatch_log_group" "handler" {
  name              = "/aws/lambda/shopops-incident-handler"
  retention_in_days = 7
}

resource "aws_lambda_function" "handler" {
  function_name    = "shopops-incident-handler"
  role             = var.lab_role_arn
  runtime          = "python3.12"
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.handler.output_path
  source_code_hash = data.archive_file.handler.output_base64sha256
  timeout          = 15

  environment {
    variables = {
      TABLE_NAME  = var.incidents_table_name
      BUCKET_NAME = var.incident_bucket_name
    }
  }

  depends_on = [aws_cloudwatch_log_group.handler]
}

resource "aws_lambda_permission" "sns" {
  statement_id  = "AllowSNSInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.handler.function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.alerts.arn
}

resource "aws_sns_topic_subscription" "handler" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.handler.arn

  depends_on = [aws_lambda_permission.sns]
}
