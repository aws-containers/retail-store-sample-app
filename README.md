## ShopOps – Project Implementation Status

### 1. Project Overview

ShopOps is a cloud-native retail application based on a microservices architecture. The project focuses on provisioning AWS infrastructure using Terraform, containerizing application services with Docker, storing container images in Amazon ECR, and deploying the application on Amazon EKS using Helm and Helmfile.

### 2. Infrastructure Provisioning – Terraform

The AWS infrastructure was provisioned using Terraform.

Implemented resources include:

- Amazon VPC with CIDR `10.20.0.0/16`.
- Two public subnets distributed across Availability Zones.
- Internet Gateway and public route table configuration.
- Amazon EKS cluster running Kubernetes `1.36`.
- Managed EKS worker node group with two `t3.medium` EC2 instances.
- Five Amazon ECR repositories.
- Amazon DynamoDB table named `Items` for Cart data storage.
- Remote Terraform state stored in Amazon S3 with state locking.

Terraform is used to manage the infrastructure lifecycle and maintain a consistent deployment configuration.

### 3. Containerization – Docker

The five application microservices were containerized using Docker:

| Microservice | ECR Repository |
|---|---|
| Cart | `retail-cart` |
| Catalog | `retail-catalog` |
| Checkout | `retail-checkout` |
| Orders | `retail-orders` |
| UI | `retail-ui` |

All five Docker images were successfully built and pushed to their corresponding Amazon ECR repositories using the `v1` image tag.

Build configuration improvements were also applied to the Orders and UI services to improve Maven dependency handling and build reliability.

### 4. Application Deployment – Amazon EKS

The application was deployed to Amazon EKS using Helm charts and Helmfile.

The following services and supporting components were deployed:

| Application Component | Supporting Component |
|---|---|
| Catalog | MySQL |
| Cart | Amazon DynamoDB |
| Orders | PostgreSQL and RabbitMQ |
| Checkout | Redis |
| UI | External LoadBalancer |

The Helmfile configuration was updated to use the five private ECR image repositories instead of the original public image references.

The Cart service was configured to use the existing DynamoDB table `Items`, with automatic table creation disabled.

### 5. Deployment Verification and Testing

The following tests were successfully performed:

- Two EKS worker nodes reached the Kubernetes `Ready` state.
- All nine application and supporting Pods reached `Running` with readiness `1/1`.
- The five Helm releases were successfully deployed.
- The Kubernetes UI Service received an external AWS LoadBalancer endpoint.
- The external application endpoint returned HTTP `200 OK`.
- The Cart-to-DynamoDB integration was tested by adding a product through the application interface.
- The DynamoDB item count increased from 1 to 2 after the test.

These results demonstrate that the application was successfully deployed and that the main service integrations were operational at the time of testing.

### 6. Current Project Status

**Completed:**
- Terraform infrastructure provisioning.
- Docker containerization of all five microservices.
- Amazon ECR image publishing.
- Amazon EKS cluster and worker node configuration.
- Helmfile-based deployment of all five microservices.
- External application exposure through AWS LoadBalancer.
- Cart integration with Amazon DynamoDB.
- Initial application availability and integration testing.

**Pending / Future Work:**
- Jenkins-based CI/CD pipeline.
- GitHub Webhook integration.
- Automated Docker builds and Trivy vulnerability scanning.
- Automated image publishing to ECR and application updates on EKS.
- Monitoring and observability using Prometheus, Grafana and/or AWS CloudWatch.
- Further application integration and end-to-end testing.
- Persistent storage improvements for supporting database services.

### 7. Deployment Architecture

GitHub Repository → Docker Build → Amazon ECR → Amazon EKS → Helm/Helmfile → ShopOps Microservices

Amazon DynamoDB is integrated with the Cart service for application data storage.

**Note:** The current deployment has been tested in an AWS Academy lab environment. Jenkins automation and the remaining monitoring and persistence improvements are not yet part of the completed implementation.