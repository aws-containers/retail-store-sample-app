# ShopOps Task 2: Infrastructure handoff

This handoff is for the Task 2 Terraform stack on branch
`feat/task-2-terraform-core`. The existing repository `README.md` describes the
upstream retail sample; this file explains our project infrastructure instead.

## Current status

The test deployment has been destroyed. At handoff, no ShopOps EKS cluster,
worker nodes, VPC, or CSI test volume remains. The shared Terraform state bucket
and lock table were intentionally kept so the next deployment can use them.

The latest infrastructure fix is commit `1d80875` (`fix(task-2): allow EBS CSI
pods to reach IMDS`).

## What Task 2 provisions

Run the Terraform root in the top-level `terraform/` directory. Do not apply the
other sample stacks under `terraform/eks/`, `terraform/ecs/`, or elsewhere in
`terraform/`.

The Task 2 root creates:

- A VPC with two public subnets and an Internet Gateway; no NAT Gateway.
- Five ECR repositories for the retail services.
- An EKS cluster and two managed `t3.medium` worker nodes.
- The AWS EBS CSI add-on.
- A worker launch template with IMDSv2 required and a hop limit of 2.

The assignment requests Kubernetes 1.30, which was unavailable for a new
cluster in this Learner Lab. This configuration uses 1.35.

## Before applying

1. Fetch and check out the branch:

   ```powershell
   git fetch origin
   git switch feat/task-2-terraform-core
   git pull
   ```

2. Start the AWS Academy Learner Lab and refresh its temporary AWS CLI
   credentials. Configure them in a local profile named `learnerlab`, including
   the session token. Never paste credentials into chat or commit them.

   ```powershell
   $env:AWS_PROFILE = "learnerlab"
   $env:AWS_DEFAULT_REGION = "us-east-1"
   aws sts get-caller-identity
   ```

   Confirm the identity is the intended Learner Lab account before continuing.
   Refresh the profile credentials when the lab session expires.

3. Confirm the shared backend resources exist in `us-east-1`:
   - S3 bucket: `shopops-tfstate-mnc-2026`
   - State key: `shopops/terraform.tfstate`
   - DynamoDB lock table: `shopops-tf-locks`

   These resources are prerequisites, not managed by this Terraform root.
   Do not destroy them; they are shared.

4. Create local configuration files and set your own current public IPv4
   address with `/32` in `eks_api_public_access_cidrs`:

   ```powershell
   Copy-Item .\terraform\backend.hcl.example .\terraform\backend.hcl
   Copy-Item .\terraform\terraform.tfvars.example .\terraform\terraform.tfvars
   ```

   Edit `terraform.tfvars` before continuing. Do not use `0.0.0.0/0`, and do
   not commit your local `terraform.tfvars` or `backend.hcl`.

## Initialize, review, and apply

From the repository root in PowerShell:

```powershell
Set-Location .\terraform
terraform init -backend-config "backend.hcl"
terraform fmt -check
terraform validate
terraform state list
terraform plan -var-file "terraform.tfvars"
```

The remote state should be empty for a fresh deployment. The last clean plan
showed `16 to add, 0 to change, 0 to destroy`. Treat that as a sanity check:
stop and investigate if the plan shows unexpected destroys, replacements, or
resources you do not recognize. Do not apply while someone else is operating on
the shared state.

Only after reviewing the plan and confirming the account:

```powershell
terraform apply -var-file "terraform.tfvars"
```

Applying creates billable resources. The Learner Lab budget is an alert, not a
spending cap. Keep the stack only as long as needed for the demo.

## Verify the cluster

```powershell
aws eks update-kubeconfig --region us-east-1 --name eks-shopops
kubectl get nodes
kubectl get pods -n kube-system | Select-String "ebs-csi"
aws eks describe-addon --cluster-name eks-shopops `
  --addon-name aws-ebs-csi-driver --region us-east-1 `
  --query "addon.{Status:status,Issues:health.issues}" --output json
```

Before using persistent volumes, confirm both nodes are `Ready`, the CSI
controller and node pods are running, and the add-on is `ACTIVE` with no issues.

## Important lessons from the first deployment

- **Do not create a standard EKS access entry for `LabRole`.** The managed node
  group manages its own node authentication entry. Adding the same worker role
  as a standard access entry caused the first node group to fail to join.
- The cluster creator receives administrator access through EKS bootstrap
  permissions. Use the intended Learner Lab identity when creating the cluster,
  and confirm the person running `kubectl` has access. Do not attach the worker
  role to the add-on as an IRSA role: the available `LabRole` has no OIDC or Pod
  Identity trust.
- The CSI controller initially could not get AWS credentials because the
  workers' IMDS hop limit was 1. The launch template now sets it to 2. This
  allows pods on those workers to reach the node role credentials. It is a
  **lab-only workaround with a broad permissions risk**, not a production
  design. Production should use a dedicated, least-privilege IRSA or Pod
  Identity role.
- If an apply fails or times out, do not immediately run `terraform apply`
  again. First inspect `terraform plan` and the AWS resource/add-on status.
  Terraform may mark the add-on tainted or plan to replace the node group.
- If CSI pods crash, inspect their logs and confirm the worker metadata hop
  limit is 2:

  ```powershell
  kubectl logs -n kube-system deployment/ebs-csi-controller `
    -c ebs-plugin --tail=80
  ```

- The API endpoint only allows the CIDRs in `terraform.tfvars`. If your public
  IP changes, update the local `/32` before applying; otherwise `kubectl` may
  time out.

## Task 5 coordination

The Kubernetes cart configuration references a DynamoDB table named
`shopops-carts`, and sets table auto-creation to `false`. This Task 2 Terraform
root does **not** create that application table. Task 5 must provision or
otherwise verify the table and ensure the cart service has the required access
before testing the application.

## Destroy after the demo

Before destroying:

- Remove the application workloads and PVCs; verify any EBS volumes are deleted.
- If images were pushed, empty the ECR repositories first. Terraform cannot
  delete non-empty repositories with the current configuration.
- Coordinate with your classmate and confirm no one still needs the cluster.

Then, from the top-level Terraform directory:

```powershell
terraform destroy -var-file "terraform.tfvars"
```

Review the destroy plan and type `yes` when prompted. This removes the
Task 2 infrastructure, but leaves the shared S3 backend bucket and DynamoDB
lock table intact. Confirm the cluster and workers are gone afterward; stopping
the Learner Lab alone does not delete AWS resources.

```powershell
aws eks list-clusters --region us-east-1
aws ec2 describe-instances --region us-east-1 `
  --filters "Name=tag:eks:cluster-name,Values=eks-shopops" `
            "Name=instance-state-name,Values=running" `
  --query "Reservations[].Instances[].InstanceId" --output text
terraform state list
```

The ShopOps cluster and worker query should return no resources, and
`terraform state list` should be empty. Do not remove the shared backend bucket
or lock table.
