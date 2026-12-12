output "vpc_id" {
  description = "ShopOps VPC ID."
  value       = aws_vpc.shopops.id
}

output "public_subnet_ids" {
  description = "IDs of the two public subnets used by EKS."
  value       = aws_subnet.public[*].id
}

output "ecr_repository_urls" {
  description = "ECR URLs for the five microservices."
  value       = { for name, repository in aws_ecr_repository.services : name => repository.repository_url }
}

output "eks_cluster_name" {
  description = "EKS cluster name."
  value       = aws_eks_cluster.shopops.name
}

output "eks_cluster_endpoint" {
  description = "Kubernetes API endpoint."
  value       = aws_eks_cluster.shopops.endpoint
}

output "configure_kubectl" {
  description = "Command to configure kubectl for this EKS cluster."
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${aws_eks_cluster.shopops.name}"
}

output "cart_dynamodb_table_name" {
  description = "DynamoDB table name expected by the Cart service."
  value       = aws_dynamodb_table.cart_items.name
}

output "cart_dynamodb_table_arn" {
  description = "DynamoDB table ARN; grant the Cart workload access through a pre-existing IAM role/policy."
  value       = aws_dynamodb_table.cart_items.arn
}

output "node_group_name" {
  description = "Managed EKS node group name."
  value       = aws_eks_node_group.shopops_v2.node_group_name
}
