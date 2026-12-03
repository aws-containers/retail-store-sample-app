output "ecr_urls" {
  value = { for k, r in aws_ecr_repository.svc : k => r.repository_url }
}

output "carts_table" {
  value = aws_dynamodb_table.carts.name
}

output "incidents_table" {
  value = aws_dynamodb_table.incidents.name
}

output "reports_bucket" {
  value = aws_s3_bucket.reports.bucket
}

output "sns_topic_arn" {
  value = aws_sns_topic.alerts.arn
}

output "lambda_name" {
  value = aws_lambda_function.incident.function_name
}