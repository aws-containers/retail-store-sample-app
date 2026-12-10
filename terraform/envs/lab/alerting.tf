module "alerting" {
  source               = "../../modules/alerting"
  asg_name             = module.eks.asg_name
  lab_role_arn         = data.aws_iam_role.lab_role.arn
  incidents_table_name = module.data.incidents_table_name
  incident_bucket_name = module.data.incident_bucket_name
}

output "sns_topic_arn" {
  value = module.alerting.sns_topic_arn
}
