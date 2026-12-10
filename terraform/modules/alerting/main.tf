# S6-M01: SNS topic + CloudWatch alarm on EKS node CPU.

# Do not encrypt with alias/aws/sns: CloudWatch alarms cannot publish
# to a topic that uses the AWS managed key.
resource "aws_sns_topic" "alerts" {
  name = "shopops-alerts"
}

resource "aws_cloudwatch_metric_alarm" "node_cpu_high" {
  alarm_name        = "shopops-node-cpu-high"
  alarm_description = "Average CPU of the EKS nodes is above 75%"

  namespace   = "AWS/EC2"
  metric_name = "CPUUtilization"
  dimensions = {
    AutoScalingGroupName = var.asg_name
  }

  statistic           = "Average"
  period              = 300 # basic EC2 monitoring = 5-minute data points
  evaluation_periods  = 1
  threshold           = 75
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"

  alarm_actions = [aws_sns_topic.alerts.arn]
}
