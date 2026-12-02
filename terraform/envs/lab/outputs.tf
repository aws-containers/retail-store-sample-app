output "lab_role_arn" {
  description = "ARN of the pre-provisioned Learner Lab IAM role"
  value       = data.aws_iam_role.lab_role.arn
}
