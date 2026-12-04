# ShopOps — Automated E-Commerce Deployment on Amazon EKS (Learner Lab)

> **Base Application:** Forked from [aws-containers/retail-store-sample-app](https://github.com/aws-containers/retail-store-sample-app)

## Overview

**ShopOps** is an end-to-end DevOps and Cloud-Native reference implementation that automates the provisioning, CI/CD delivery, observability, autoscaling, and serverless incident remediation of a 5-microservice e-commerce platform (`ui`, `catalog`, `cart`, `orders`, `checkout`) on **Amazon EKS**.

The architecture is engineered specifically for **AWS Academy Learner Lab** constraints:

* **Zero Static Credentials:** Exclusively reuses the pre-configured `LabRole` IAM role across EKS control plane, worker nodes, Jenkins EC2, and AWS Lambda.

* **FinOps-Optimized Networking & Storage:** Uses two public subnets with an Internet Gateway (eliminating the \~\$35/month NAT Gateway cost) and runs lightweight in-cluster databases alongside On-Demand **Amazon DynamoDB** (`PAY_PER_REQUEST`).

* **Automated Session Teardown:** Includes a mandatory cleanup script (`scripts/cleanup.sh`) to keep total lab expenditure around **\~\$5** across 4-hour lab sessions.

## Target Architecture

```
Developer ──► GitHub (Webhook) ──► Jenkins (EC2 t3.small + LabRole)
                                      │
                                      ├─► Docker Build
                                      ├─► Trivy Security Scan
                                      ├─► Push to Amazon ECR
                                      └─► kubectl rollout ──► Amazon EKS (v1.30, 2x t3.medium)
                                                                │
          ┌─────────────────────────────────────────────────────┤
          ▼                                                     ▼
  Namespace: retail                                   Namespace: monitoring
  ├── ui (LoadBalancer)                               ├── Prometheus (EBS gp3)
  ├── catalog  ──► MySQL (Pod)                        └── Grafana (EBS gp3)
  ├── cart     ──► Amazon DynamoDB (shopops-carts)
  ├── orders   ──► PostgreSQL (Pod)                   AWS Managed & Serverless
  └── checkout ──► Redis (Pod)                        └── CloudWatch Alarm (Node CPU > 75%)
                                                            └── SNS Topic ──► Python Lambda
                                                                                ├── DynamoDB (shopops-incidents)
                                                                                └── S3 Archive (JSON Report)

```

## Repository Structure

```
shopops/
├── Jenkinsfile                     # Automated CI/CD pipeline (Build -> Trivy -> ECR -> EKS)
├── terraform/                      # Infrastructure as Code (VPC, EKS, ECR, DynamoDB, Jenkins, Serverless)
│   ├── main.tf
│   ├── vpc.tf
│   ├── jenkins.tf
│   └── serverless.tf
├── k8s/                            # Kubernetes manifests & HorizontalPodAutoscaler
│   ├── base/                       # Unified 5-microservice minimal manifests
│   └── hpa-ui.yaml                 # HPA configuration (2 to 5 replicas)
├── monitoring/                     # Observability stack configs & exported dashboards
│   ├── storageclass-gp3.yaml
│   ├── prometheus-rules.yaml       # CrashLoopBackOff alert rules
│   └── grafana-dashboard.json      # Exported cluster & app dashboard
├── lambda/                         # Serverless incident handler
│   └── remediation.py              # Logs SNS alerts to DynamoDB & archives JSON in S3
├── scripts/
│   └── cleanup.sh                  # Mandatory FinOps teardown script for Learner Lab sessions
└── docs/
    └── post-mortem.md              # 1-page blameless incident post-mortem

```

## Prerequisites

* **AWS Academy Learner Lab** active session (`us-east-1`) with `LabRole` verified:

  ```
  aws iam get-role --role-name LabRole
  
  ```

* Local CLI tools installed:

  * `aws-cli` (v2+)

  * `terraform` (v1.6+)

  * `kubectl` (v1.30+)

  * `helm` (v3+)

  * `docker`

## Quick Start & Deployment Guide

### 1. Provision AWS Infrastructure with Terraform

Initialize the remote state backend (S3 + DynamoDB lock) and provision the VPC, ECR repositories, DynamoDB tables (`shopops-carts`, `shopops-incidents`), Jenkins EC2 (`t3.small`), and Amazon EKS cluster (`eks-shopops`):

```
cd terraform/
terraform init
terraform plan -out=tfplan
terraform apply tfplan

```

Configure `kubectl` to connect to the newly created EKS cluster:

```
aws eks update-kubeconfig --name eks-shopops --region us-east-1
kubectl get nodes

```

### 2. Deploy Microservices (`retail` Namespace)

Deploy the 5 retail store services and connect the `cart` service to the `shopops-carts` DynamoDB table:

```
kubectl create namespace retail
kubectl apply -f k8s/base/ -n retail
kubectl apply -f k8s/hpa-ui.yaml -n retail

# Retrieve the external LoadBalancer URL for the storefront UI
kubectl get svc ui -n retail -w

```

### 3. Configure Jenkins CI/CD Pipeline

1. Access Jenkins at `http://<JENKINS_EC2_PUBLIC_IP>:8080`.

2. Create a **Pipeline** job pointing to this repository's `Jenkinsfile`.

3. Configure a **GitHub Webhook** (`http://<JENKINS_EC2_PUBLIC_IP>:8080/github-webhook/`) for `push` events.

4. Any commit to `src/ui` triggers:
   `Docker Build` -> `Trivy Vulnerability Scan` -> `Amazon ECR Push` -> `kubectl set image` + `rollout status`.

### 4. Deploy Observability Stack (`monitoring` Namespace)

Install `kube-prometheus-stack` with persistent `gp3` EBS volumes:

```
kubectl create namespace monitoring
kubectl apply -f monitoring/storageclass-gp3.yaml

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

helm install monitoring prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  --set prometheus.prometheusSpec.storageSpec.volumeClaimTemplate.spec.storageClassName=gp3 \
  --set grafana.persistence.enabled=true \
  --set grafana.persistence.storageClassName=gp3

kubectl apply -f monitoring/prometheus-rules.yaml -n monitoring

```

### 5. Validate Serverless Remediation & Resilience

* **Autoscaling & Rollback Test:**

  ```
  kubectl get hpa -n retail -w
  kubectl rollout history deployment/ui -n retail
  kubectl rollout undo deployment/ui -n retail
  
  ```

* **CloudWatch -> SNS -> Lambda Test:** Trigger the EKS node CPU alarm (`> 75%`) and verify incident records in the `shopops-incidents` DynamoDB table and JSON reports in the S3 archive bucket.

## FinOps Protocol & Mandatory Teardown

> **CRITICAL:** AWS Academy Learner Lab sessions expire every 4 hours. Always execute the teardown script before ending a session to prevent orphaned LoadBalancers or EBS volumes from draining lab credits.

```
chmod +x scripts/cleanup.sh
./scripts/cleanup.sh

```

What `scripts/cleanup.sh` executes:

```
kubectl delete svc --all -n retail
helm uninstall monitoring -n monitoring
kubectl delete pvc --all -n monitoring
cd terraform/ && terraform destroy -auto-approve

```

Verify zero remaining billable resources via CLI:

```
aws elb describe-load-balancers --region us-east-1
aws elbv2 describe-load-balancers --region us-east-1
aws ec2 describe-volumes --filters Name=status,Values=available --region us-east-1

```

## Team & Deliverables

| Developer | Track | Key Responsibilities | 
| ----- | ----- | ----- | 
| **Developer 1** | Infrastructure, CI/CD & Serverless | Terraform (`VPC`, `EKS`, `ECR`, `DynamoDB`), Jenkins EC2 & `Jenkinsfile`, CloudWatch/SNS/Lambda remediation, `cleanup.sh` | 
| **Developer 2** | Kubernetes, Observability & SRE | `retail` namespace manifests, DynamoDB cart integration, Prometheus/Grafana (`gp3`), HPA load testing, Rollback & Post-Mortem | 

### Project Deliverables Checklist

* \[x\] Reproducible Git repository with modular Terraform & Kubernetes manifests

* \[x\] Automated Jenkins CI/CD pipeline with Trivy security scanning

* \[x\] Persistent Prometheus & Grafana dashboards + alert rule validation

* \[x\] Serverless incident remediation pipeline (CloudWatch -> SNS -> Lambda -> DynamoDB/S3)

* \[x\] Blameless Post-Mortem (`docs/post-mortem.md`) & FinOps teardown verification