resource "aws_eks_cluster" "shopops" {
  name     = "eks-shopops"
  role_arn = data.aws_iam_role.lab.arn
  version  = var.eks_version

  access_config {
    authentication_mode                         = "API_AND_CONFIG_MAP"
    bootstrap_cluster_creator_admin_permissions = true
  }

  vpc_config {
    subnet_ids              = aws_subnet.public[*].id
    endpoint_private_access = true
    endpoint_public_access  = true
    public_access_cidrs     = var.eks_api_public_access_cidrs
  }

  depends_on = [
    aws_internet_gateway.shopops,
    aws_route_table_association.public,
  ]

  tags = {
    Name = "eks-shopops"
  }
}

resource "aws_eks_node_group" "workers" {
  cluster_name    = aws_eks_cluster.shopops.name
  node_group_name = "shopops-workers"
  node_role_arn   = data.aws_iam_role.lab.arn
  subnet_ids      = aws_subnet.public[*].id
  instance_types  = ["t3.medium"]
  ami_type        = "AL2023_x86_64_STANDARD"

  scaling_config {
    desired_size = 2
    min_size     = 2
    max_size     = 2
  }

  update_config {
    max_unavailable = 1
  }

  depends_on = [aws_eks_cluster.shopops]

  tags = {
    Name = "shopops-workers"
  }
}

resource "aws_eks_access_entry" "lab" {
  cluster_name  = aws_eks_cluster.shopops.name
  principal_arn = data.aws_iam_role.lab.arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "lab_retail_admin" {
  cluster_name  = aws_eks_cluster.shopops.name
  principal_arn = data.aws_iam_role.lab.arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSAdminPolicy"

  access_scope {
    type       = "namespace"
    namespaces = ["retail"]
  }

  depends_on = [aws_eks_access_entry.lab]
}

resource "aws_eks_addon" "ebs_csi" {
  cluster_name             = aws_eks_cluster.shopops.name
  addon_name               = "aws-ebs-csi-driver"
  service_account_role_arn = data.aws_iam_role.lab.arn

  depends_on = [aws_eks_node_group.workers]
}
