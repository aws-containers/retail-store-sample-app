# ADR-0002: Continuous Integration and Delivery Architecture

| Attribute | Value |
|---|---|
| Status | Accepted |
| Date | 2026-11-28 |
| Related decision | ADR-0001 |
| Validation | Pending |

## Context

The upstream AWS Retail Store Sample App implements a release-driven application distribution model using GitHub Actions, Nx, Docker Buildx, Amazon ECR Public and GitHub Releases.

The target project requires a continuous delivery model for a disposable cloud-native application environment running on Amazon EKS.

The complete source-to-runtime lifecycle must be preserved while minimizing application engineering overhead and unnecessary infrastructure and CI execution costs.

## Decision

GitHub Actions will provide continuous integration and container image publishing. Argo CD will provide GitOps-based continuous delivery to Amazon EKS.

Existing upstream application engineering mechanisms will be retained wherever practical.

### Continuous Integration

Pull requests targeting the main branch will undergo application validation using the existing semantic pull request checks, Lefthook and Nx-based build and testing mechanisms.

Dedicated modular workflows will introduce:

- Static Application Security Testing (SAST).
- Software Composition Analysis (SCA).
- Secrets scanning.

Required validation checks will eventually protect the main branch against changes that violate established quality and security policies.

### Container Build and Publishing

Successful changes to the main branch will initiate the application delivery pipeline.

The existing Nx container build orchestration and Docker Buildx mechanisms will be reused.

Container images will initially target the linux/amd64 architecture.

Images will be tagged using the source Git commit SHA and published to private Amazon ECR repositories.

Container vulnerability scanning and SBOM generation will be integrated into the delivery pipeline.

The pipeline must ensure that the images scanned are the same images subsequently published or promoted for deployment.

AWS authentication will use GitHub Actions OIDC federation and Terraform-managed IAM roles rather than persistent AWS credentials.

### Continuous Delivery

Application deployment will follow the GitOps model.

The delivery pipeline will update the desired application state in Git following successful image validation and publishing.

Argo CD will reconcile the desired state with the application workloads running on Amazon EKS.

Existing Helm charts will be reused and adapted as necessary.

Image digests should be used for deployment references where practical to ensure immutability and traceability.

### End-to-End Testing

The existing Docker Compose and Kubernetes end-to-end testing capabilities will be preserved.

Initially, the E2E workflow will be executed manually to reduce unnecessary CI execution time and resource consumption.

Existing functional tests, distributed tracing assertions and load generation mechanisms will also be evaluated for reuse in security validation scenarios.

### Open-Source Attribution

The existing OSS attribution workflow and associated tooling will be retained.

Open-source attribution, dependency vulnerability scanning and SBOM generation will be treated as complementary software supply chain capabilities.

### Workflow Modularity

Individual responsibilities will be implemented using dedicated GitHub Actions workflow files.

Reusable workflows and explicit job dependencies will provide orchestration where execution ordering is required.

## Workflow Decision Register

| Component | Decision | Rationale |
|---|---|---|
| pr.yaml | Adapt | Preserve existing application validation |
| artifacts.yaml | Adapt | Reuse container build orchestration and introduce private ECR publishing |
| publish-build.yml | Adapt | Support automatic and manual delivery |
| release-please.yml | Remove | Eliminate dependency on upstream release automation |
| e2e-test.yml | Adapt | Preserve E2E capabilities with manual execution initially |
| oss.yml | Retain | Preserve open-source attribution |
| setup-env | Retain | Reuse centralized toolchain management |
| setup-docker | Adapt | Simplify container build architecture |
| SAST workflow | Introduce | Source code security |
| SCA workflow | Introduce | Dependency vulnerability detection |
| Secrets workflow | Introduce | Credential exposure detection |
| Container scanning workflow | Introduce | Container image security |
| SBOM workflow | Introduce | Software component inventory |
| GitOps workflow | Introduce | Automated desired-state updates |

## Alternatives Considered

### Retain the upstream release-driven model

This would preserve the original application distribution architecture but introduce release management dependencies that are unnecessary for continuous delivery into the target environment.

### Implement a monolithic CI/CD workflow

This would simplify some execution dependencies but reduce maintainability and the ability to independently evolve security and delivery capabilities.

### Modular continuous delivery architecture

This approach preserves existing application engineering mechanisms while providing clear separation between application validation, security scanning, artifact publishing and GitOps delivery.

## Consequences

### Benefits

- Reduced application engineering and maintenance overhead.
- Automated source-to-runtime delivery.
- Traceability between source code, container images and deployed workloads.
- Independent evolution of security capabilities.
- Reduced unnecessary CI execution.
- Reuse of existing testing and load generation mechanisms.

### Trade-offs and limitations

- Modular workflows require explicit execution dependencies.
- Container images must be transferred or promoted consistently between isolated CI jobs.
- Manual E2E execution initially provides less automatic regression coverage.
- Initial AMD64-only publishing limits deployment architecture options.
- Existing upstream action versions and toolchain configurations require subsequent security and reproducibility reviews.
- Security enforcement policies and image promotion mechanisms require further implementation decisions.

## Validation

The architecture will be validated through:

- Successful pull request validation.
- Full baseline build and testing of all five microservices.
- Successful execution of dedicated security workflows.
- Container image scanning and SBOM generation.
- Private ECR publishing using GitHub OIDC.
- Traceability between Git commits, container images and deployed workloads.
- Successful Argo CD reconciliation to Amazon EKS.
- Functional validation of the deployed application.
- Repeatable deployment and destruction of the target environment.

Validation results will be documented progressively.

## Guiding Principle

Preserve existing application engineering capabilities while introducing a complete, modular and reproducible DevSecOps delivery architecture.
