resource "aws_eks_cluster" "shopops" {
  name     = var.cluster_name
  role_arn = var.cluster_role_arn
  version  = var.kubernetes_version

  access_config {
    authentication_mode                         = "API_AND_CONFIG_MAP"
    bootstrap_cluster_creator_admin_permissions = true
  }

  vpc_config {
    subnet_ids              = aws_subnet.public[*].id
    endpoint_private_access = true
    endpoint_public_access  = true
    public_access_cidrs     = var.cluster_endpoint_public_access_cidrs
  }

  tags = merge(local.common_tags, {
    Name = var.cluster_name
  })

  depends_on = [
    aws_internet_gateway.shopops,
    aws_route_table_association.public
  ]
}


resource "aws_eks_addon" "standard" {
  for_each = toset([
    "vpc-cni",
    "coredns",
    "kube-proxy"
  ])

  cluster_name                = aws_eks_cluster.shopops.name
  addon_name                  = each.value
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  depends_on = [aws_eks_node_group.shopops_v2]
}

resource "aws_eks_addon" "ebs_csi" {
  count                       = var.ebs_csi_role_arn != "" ? 1 : 0
  cluster_name                = aws_eks_cluster.shopops.name
  addon_name                  = "aws-ebs-csi-driver"
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
  service_account_role_arn    = var.ebs_csi_role_arn != "" ? var.ebs_csi_role_arn : null

  depends_on = [aws_eks_node_group.shopops_v2]
}


resource "aws_eks_node_group" "shopops_v2" {
  cluster_name    = aws_eks_cluster.shopops.name
  node_group_name = "${var.cluster_name}-nodes-v2"
  node_role_arn   = var.recovery_node_role_arn
  subnet_ids      = aws_subnet.public[*].id

  capacity_type  = "ON_DEMAND"
  instance_types = [var.node_instance_type]
  ami_type       = "AL2023_x86_64_STANDARD"

  scaling_config {
    min_size     = 2
    max_size     = 2
    desired_size = 2
  }

  update_config {
    max_unavailable = 1
  }

  labels = {
    workload = "retail"
    recovery = "true"
  }

  tags = merge(local.common_tags, {
    Name = "${var.cluster_name}-nodes-v2"
  })

  depends_on = [aws_eks_cluster.shopops]
}