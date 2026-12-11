region             = "us-east-1"
project_name       = "shopops"
environment        = "lab"
cluster_name       = "shopops-eks"
kubernetes_version = "1.36"

# IMPORTANT: use the exact pre-created role ARNs found in the Learner Lab IAM console.
# The cluster role and the node role have different trust relationships.
cluster_role_arn = "arn:aws:iam::797281815669:role/c241460a6054000l19024590t1w797281-LabEksClusterRole-OcDlasflTfIU"
node_role_arn    = "arn:aws:iam::797281815669:role/c241460a6054000l19024590t1w797281815-LabEksNodeRole-n1qvvfPKGcpP"

# Leave empty only if the node role already has the required EBS CSI policy.
ebs_csi_role_arn = ""

# Replace this with your own public IP followed by /32.
cluster_endpoint_public_access_cidrs = ["154.251.180.117/32"]

vpc_cidr           = "10.20.0.0/16"
node_instance_type = "t3.medium"
cart_table_name    = "Items"





recovery_node_role_arn = "arn:aws:iam::797281815669:role/LabRole"