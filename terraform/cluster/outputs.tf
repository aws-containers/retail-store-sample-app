output "cluster_name" {
  value = aws_eks_cluster.this.name
}

output "nodegroup_name" {
  value = aws_eks_node_group.workers.node_group_name
}

output "kubeconfig_command" {
  value = "aws eks update-kubeconfig --name ${aws_eks_cluster.this.name} --region ${var.region}"
}