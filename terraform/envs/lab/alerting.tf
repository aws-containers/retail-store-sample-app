module "alerting" {
  source   = "../../modules/alerting"
  asg_name = module.eks.asg_name
}

output "sns_topic_arn" {
  value = module.alerting.sns_topic_arn
}
