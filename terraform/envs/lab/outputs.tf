output "lab_role_arn" {
  description = "ARN of the pre-provisioned Learner Lab IAM role"
  value       = data.aws_iam_role.lab_role.arn
}


output "vpc_id" {
  value = module.network.vpc_id
}

output "public_subnet_ids" {
  value = module.network.public_subnet_ids
}

output "ecr_repository_urls" {
  description = "Map of service name to ECR repository URL"
  value       = module.ecr.ecr_repository_urls
}


output "cluster_name" {
  description = "EKS cluster name"
  value       = module.eks.cluster_name
}

output "endpoint" {
  description = "EKS cluster API server endpoint"
  value       = module.eks.endpoint
}

output "node_group_name" {
  description = "EKS managed node group name"
  value       = module.eks.node_group_name
}

output "asg_name" {
  description = "Auto Scaling Group name backing the EKS node group"
  value       = module.eks.asg_name
}