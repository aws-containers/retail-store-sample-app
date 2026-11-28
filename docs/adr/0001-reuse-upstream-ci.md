# ADR-0001: Reuse Upstream Application and CI Mechanisms

| Attribute | Value |
|---|---|
| Status | Accepted |
| Date | 2026-11-28 |
| Application baseline | AWS Retail Store Sample App v1.6.3 |
| Baseline commit | `d7a380b` |
| Validation | Pending |

## Context

The project aims to provide disposable cloud-native application infrastructure for end-to-end security scenarios, covering software supply chain security, continuous integration, GitOps-based continuous delivery, cloud infrastructure security and runtime protection.

The AWS Retail Store Sample App provides a realistic microservices-based application with an established build, testing and container packaging ecosystem.

The upstream GitHub repository already provides:

- GitHub Actions workflows for pull request validation, testing and artifact publishing.
- Nx-based build and task orchestration.
- Centralized toolchain management through mise.
- Yarn-based dependency management.
- Lefthook-based code quality checks.
- Docker and Docker Buildx integration.
- Existing application Dockerfiles and Helm charts.
- Unit, integration and end-to-end testing capabilities.

## Decision

The project will be developed as a GitHub fork of the AWS Retail Store Sample App, retaining its existing application engineering mechanisms wherever practical.

GitHub Actions will serve as the continuous integration platform, while Argo CD will provide GitOps-based continuous delivery to Amazon EKS.

The implementation will follow the principles of Retain, Adapt, Remove, Introduce and Document.

### Retain

- Application source code and microservices architecture.
- Nx build and task orchestration.
- Existing application Dockerfiles and Helm charts.
- mise toolchain configuration.
- Yarn dependency management.
- Lefthook code quality checks.
- Existing application testing mechanisms.
- Reusable GitHub Actions where applicable.
- Upstream licensing and open-source attribution.

### Adapt

- GitHub Actions workflows to align with the project architecture.
- Container publishing workflows to use private Amazon ECR repositories.
- Workflow permissions and AWS authentication using OIDC.
- Existing EKS Terraform configuration where suitable.
- Project README and developer documentation.

### Remove

Upstream-specific functionality that does not serve the project objectives will be removed only after its dependencies and operational impact have been evaluated.

Potential candidates include upstream release automation and deployment configurations for AWS services outside the target EKS architecture.

### Introduce

- Static Application Security Testing (SAST).
- Software Composition Analysis (SCA).
- Secrets scanning.
- Container image vulnerability scanning.
- Software Bill of Materials (SBOM) generation.
- GitOps-based continuous delivery using Argo CD.
- Public HTTPS access through AWS ALB, Kubernetes Ingress, ACM and DNS.
- Automated infrastructure provisioning and destruction.
- Security platform integration and reproducible security scenarios.

Security capabilities will be implemented using dedicated, modular GitHub Actions workflows. Explicit workflow dependencies will be used where execution ordering is required.

## Guiding Principle

Reuse application engineering. Build security engineering.

Preserve the completeness of the architecture while minimizing implementation complexity.
