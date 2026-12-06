output "cluster_name" {
  description = "EKS cluster name."
  value       = aws_eks_cluster.shopops.name
}

output "cluster_endpoint" {
  description = "EKS API endpoint."
  value       = aws_eks_cluster.shopops.endpoint
}

output "ecr_repository_urls" {
  description = "ECR URLs for the five ShopOps services."
  value       = { for name, repo in aws_ecr_repository.service : name => repo.repository_url }
}
