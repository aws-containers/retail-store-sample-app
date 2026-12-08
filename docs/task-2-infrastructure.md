# Task 2: Terraform networking, ECR, and EKS

This Terraform root provisions the ShopOps VPC, ECR repositories, EKS cluster,
two managed `t3.medium` worker nodes, and the EBS CSI add-on. It uses two public
subnets and an Internet Gateway, with no NAT Gateway.

The project brief requests EKS 1.30, which is not available for new clusters.
The configuration therefore uses EKS 1.35.

The cluster creator receives administrator access through EKS bootstrap
permissions. The managed node group manages its own node authentication entry;
the worker role is not also registered as a standard human access entry.

The EBS CSI add-on uses the worker node instance role for its EC2 volume API
calls because the Learner Lab `LabRole` has no OIDC or Pod Identity trust. The
role's EBS actions were checked with IAM policy simulation. A worker launch
template sets the IMDSv2 hop limit to 2 so the CSI controller pods can retrieve
the node role credentials. This lab-only fallback exposes the node role's
permissions to pods that can access instance metadata; do not use this pattern
for production.

## Prerequisites

- Start the AWS Academy Learner Lab and configure its temporary AWS CLI profile.
- Confirm the existing `LabRole` is intended for the EKS cluster, worker nodes,
  and has the EBS volume permissions needed by the CSI add-on. Do not create
  or modify IAM roles or policies.
- Confirm the remote state bucket `shopops-tfstate-mnc-2026` and DynamoDB lock
  table `shopops-tf-locks` exist in `us-east-1`.
- Set `eks_api_public_access_cidrs` to your public IPv4 address with `/32`.
  Do not use `0.0.0.0/0`.

## Initialize and review

From the repository root in PowerShell:

```powershell
Copy-Item .\terraform\backend.hcl.example .\terraform\backend.hcl
Copy-Item .\terraform\terraform.tfvars.example .\terraform\terraform.tfvars
```

Edit `terraform.tfvars` with your own trusted EKS API CIDR. Then run:

```powershell
Set-Location .\terraform
terraform init -backend-config "backend.hcl"
terraform validate
terraform plan -var-file "terraform.tfvars"
```

Review the plan and verify the active AWS account before applying. Applying
creates billable resources; the $10 budget is an alert, not a spending cap.
Do not apply if the LabRole permissions or EBS CSI setup are uncertain.

After an approved apply, retrieve the cluster and repository details with:

```powershell
terraform output cluster_name
terraform output ecr_repository_urls
```

## Cleanup

Use a Bash-compatible shell after the project demo. The cleanup script requires
the expected account ID and cluster confirmation, then removes project
Kubernetes services and PVCs before destroying the Terraform-managed stack.
