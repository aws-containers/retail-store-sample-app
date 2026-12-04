output "carts_table_name" { value = aws_dynamodb_table.carts.name }
output "carts_table_arn" { value = aws_dynamodb_table.carts.arn }
output "incidents_table_name" { value = aws_dynamodb_table.incidents.name }
output "incidents_table_arn" { value = aws_dynamodb_table.incidents.arn }
output "incident_bucket_name" { value = terraform_data.incident_bucket.output }
output "incident_bucket_arn" { value = "arn:aws:s3:::${terraform_data.incident_bucket.output}" }
