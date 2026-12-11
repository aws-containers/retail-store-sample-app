# ShopOps — DevOps Automation & CI/CD on AWS

**Automating Cloud Infrastructure, Container Delivery, and Kubernetes Deployment**

ShopOps is a DevOps automation project designed to demonstrate an end-to-end cloud deployment workflow using Infrastructure as Code, containerization, continuous integration, container image security scanning, and Kubernetes orchestration on Amazon Web Services (AWS).

The project combines Terraform, Docker, Jenkins, Amazon ECR, Amazon EKS, and Helmfile to establish a repeatable deployment process for a microservices-based application.

---

## 1. Project Objectives

The main objective is to automate the application delivery lifecycle while maintaining a clearly structured and reproducible cloud infrastructure.

The project focuses on:

- Provisioning cloud infrastructure using Terraform.
- Containerizing application microservices with Docker.
- Automating CI/CD workflows using Jenkins.
- Triggering pipeline executions through GitHub Webhooks.
- Executing automated unit tests.
- Scanning container images for known vulnerabilities using Trivy.
- Publishing versioned images to Amazon ECR.
- Deploying Kubernetes workloads to Amazon EKS using Helmfile.
- Validating deployment health through Kubernetes rollout checks.

## 2. Technology Stack

| Technology | Purpose |
|---|---|
| AWS | Cloud infrastructure provider |
| Terraform | Infrastructure as Code |
| GitHub | Source code and version control |
| Jenkins | CI/CD automation |
| Docker | Containerization |
| Trivy | Container vulnerability scanning |
| Amazon ECR | Container image registry |
| Amazon EKS | Managed Kubernetes orchestration |
| Kubernetes | Container workload management |
| Helmfile | Kubernetes release management |
| Amazon DynamoDB | Cart data persistence |

## 3. Architecture Overview

The architecture separates infrastructure provisioning, continuous integration, container image management, and application deployment.

### CI/CD workflow

```mermaid
flowchart TD
    A[Developer] --> B[GitHub Repository]
    B --> C[GitHub Webhook]
    C --> D[Jenkins Multibranch Pipeline]
    D --> E[Checkout Source Code]
    E --> F[Unit Tests]
    F --> G[Docker Image Build]
    G --> H[Trivy Security Scan]
    H --> I[Push Images to Amazon ECR]
    I --> J[Helmfile Validation]
    J --> K[Deploy to Amazon EKS]
    K --> L[Kubernetes Rollout Verification]
```

### AWS infrastructure

```mermaid
flowchart TB
    T[Terraform] --> V[VPC and Networking]
    T --> E[EKS Cluster]
    T --> R[Amazon ECR Repositories]
    T --> D[DynamoDB]
    T --> J[Jenkins EC2]

    J --> E
    J --> R
    E --> P[Kubernetes Pods]
    P --> S[Application Services]
    P --> D
```

## 4. Infrastructure as Code — Terraform

Terraform is used to provision and manage the AWS infrastructure required by the project.

The infrastructure includes:

- VPC and networking resources.
- Amazon EKS cluster and worker node group.
- Amazon ECR repositories for application services.
- Amazon DynamoDB resources.
- Jenkins EC2 infrastructure.
- Supporting security groups and access configurations.

Terraform state is stored remotely in Amazon S3, with a DynamoDB-based locking mechanism configured for state coordination.

This approach makes infrastructure management more consistent and reduces dependence on manual resource creation.

## 5. Containerization — Docker

The application is composed of five microservices:

| Service | Container image repository |
|---|---|
| UI | `retail-ui` |
| Catalog | `retail-catalog` |
| Cart | `retail-cart` |
| Orders | `retail-orders` |
| Checkout | `retail-checkout` |

Each service is packaged into an independent Docker image.

This provides consistent application packaging and allows services to be built, distributed, and deployed independently.

## 6. Continuous Integration — Jenkins

Jenkins is deployed on an AWS EC2 instance and configured with a Multibranch Pipeline connected to the GitHub repository.

GitHub Webhooks notify Jenkins when repository changes are pushed, allowing the corresponding branch pipeline to execute automatically.

### CI pipeline stages

**1. Source Checkout**

Jenkins retrieves the source code from the selected GitHub branch.

**2. Unit Testing**

The pipeline executes the available automated unit tests to validate application components.

**3. Docker Build**

Docker images are built for the five microservices.

**4. Security Scanning**

Trivy scans the generated container images for known security vulnerabilities.

Scan findings are recorded as part of the pipeline execution. A successful scan stage does not necessarily mean that all vulnerabilities have been eliminated.

**5. Publish Images**

The generated images are tagged with build-related version information and pushed to their corresponding Amazon ECR repositories.

**6. Helmfile Validation**

The deployment configuration is validated and rendered before deployment.

## 7. Continuous Deployment — Amazon EKS

The deployment stage automates the release of application workloads to the Amazon EKS cluster.

The process includes:

1. Authenticating with AWS using Jenkins-managed credentials.
2. Updating the Kubernetes configuration using AWS CLI.
3. Connecting to the target EKS cluster.
4. Verifying Kubernetes node availability.
5. Executing Helmfile synchronization.
6. Checking Kubernetes deployment rollout status.
7. Displaying the final status of deployments, pods, services, and Helm releases.

The deployment uses Helmfile to manage Kubernetes application releases.

### Deployment verification

The following commands can be used to inspect the deployed application:

```bash
kubectl get nodes

kubectl get deployments -n default

kubectl get pods -n default -o wide

kubectl get services -n default

helm list -n default
```

## 8. AWS Credentials and Security

AWS credentials are managed through Jenkins Credentials rather than being embedded in the source code.

The pipeline references the following Jenkins credential identifiers:

- `aws-voclabs-access-key`
- `aws-voclabs-secret-key`
- `aws-voclabs-session-token`

The pipeline also uses `set +x` to avoid shell command tracing while handling sensitive values.

Security considerations include:

- Keeping credentials outside the Git repository.
- Using controlled network access through security groups.
- Scanning container images with Trivy.
- Separating infrastructure provisioning from application deployment.
- Validating deployment health after synchronization.

## 9. Branching and Automation Strategy

The project uses GitHub branches with Jenkins Multibranch Pipeline integration.

The intended strategy is:

| Workflow | Purpose |
|---|---|
| CI | Validate source changes through tests, image builds, and security scanning |
| CD | Deploy approved application versions to the EKS environment |
| GitHub Webhook | Trigger pipeline execution after repository updates |

During the end-to-end demonstration, the `ci/cd` branch is temporarily enabled for deployment validation alongside `main`.

The long-term strategy is to execute CI across development branches while controlling automatic deployment to the approved release branch.

## 10. Monitoring and Validation

Pipeline and deployment validation are performed using:

- Jenkins stage results and console logs.
- Unit test results.
- Trivy scan reports.
- Amazon ECR image repositories and image tags.
- Amazon EKS cluster status.
- Kubernetes deployment and pod status.
- Helm release information.
- Application availability through the exposed application endpoint.

These checks provide evidence that each delivery stage has executed as expected.

## 11. End-to-End Demonstration

The project demonstration follows this sequence:

1. Open the deployed application and verify its availability.
2. Perform an application operation and verify the corresponding data persistence.
3. Inspect the AWS infrastructure, including EC2, security groups, EKS, ECR, and DynamoDB.
4. Show the Terraform-managed infrastructure configuration.
5. Push a controlled source repository change to GitHub.
6. Show the GitHub Webhook triggering Jenkins.
7. Follow the CI/CD stages in Jenkins.
8. Verify the container images published to ECR.
9. Verify the Kubernetes deployment and rollout in EKS.
10. Reopen the application and confirm its availability.
> CI/CD pipeline verification: automated build triggered by GitHub push.

## 12. Project Outcomes

This project demonstrates how several DevOps practices can be integrated into a unified cloud delivery workflow:

- Automated infrastructure provisioning.
- Container-based application packaging.
- Automated source validation.
- Container security scanning.
- Centralized container image management.
- Kubernetes-based application deployment.
- Automated deployment verification.

The result is a practical demonstration of the integration between Infrastructure as Code, CI/CD automation, container technologies, and cloud-native orchestration.

---

**Project:** ShopOps DevOps Automation  
**Cloud Provider:** Amazon Web Services (AWS)  
**Container Orchestration:** Amazon EKS  
**CI/CD Platform:** Jenkins  
**Infrastructure as Code:** Terraform
