![Banner](./docs/images/Cyber-Office-AWS-to-Cloud-Security.png)

# Disposable Cloud-Native Infrastructure for End-to-End Security Scenarios

This project builds upon the [AWS Retail Store Sample App](https://github.com/aws-containers/retail-store-sample-app).

A reusable cloud-native engineering project designed to provision, deploy, secure, observe and destroy application environments for practical cybersecurity experimentation and validation.

The project uses the AWS Retail Store Sample App as a reference microservices application and extends it with automated DevSecOps pipelines, Infrastructure as Code, GitOps delivery and end-to-end security scenarios.

> **Project status:** Active development. Target architecture and implementation decisions are documented progressively as capabilities are implemented and validated.

## Objectives

- Provision reproducible and disposable cloud-native infrastructure.
- Implement an automated source-to-runtime DevSecOps lifecycle.
- Integrate security controls throughout the software supply chain.
- Deploy containerized microservices using Kubernetes and GitOps.
- Provide realistic workloads for cloud security and runtime security experimentation.
- Generate application activity and security telemetry for detection and response scenarios.
- Minimize infrastructure costs through repeatable deployment and destruction.
- Document architectural decisions, implementation procedures and validation results.

## Target Architecture

The target architecture combines four complementary engineering domains:

- **Application engineering:** Microservices, application builds, testing and containerization.
- **DevSecOps:** Automated CI, security scanning, artifact management and GitOps delivery.
- **Cloud infrastructure:** Terraform-managed AWS infrastructure and Amazon EKS.
- **Security engineering:** Cloud security posture, workload protection, runtime security, detection and response.

```mermaid
flowchart TD
    DEV[Source Code] --> CI[GitHub Actions CI]
    CI --> SEC[Security Validation]
    SEC --> BUILD[Container Build]
    BUILD --> SCAN[Image Scanning and SBOM]
    SCAN --> ECR[Amazon ECR]
    ECR --> GITOPS[GitOps Desired State]
    GITOPS --> ARGO[Argo CD]
    ARGO --> EKS[Amazon EKS]

    TF[Terraform] --> EKS
    TF --> AWS[AWS Infrastructure]
    AWS --> EKS

    USER[Application Users] --> ALB[Application Load Balancer]
    ALB --> EKS

    EKS --> TELEMETRY[Security and Application Telemetry]
    AWS --> TELEMETRY
    TELEMETRY --> SOC[Security Monitoring and Response]
```

This diagram represents the target architecture rather than the currently deployed environment.

## Reference Application

The project is based on the [AWS Retail Store Sample App](https://github.com/aws-containers/retail-store-sample-app), a distributed retail application designed to demonstrate containerized application architectures.

![Retail Store Application](./docs/images/screenshot.png)

### Application Architecture

![Application Architecture](./docs/images/architecture.png)

The application provides multiple independent microservices, heterogeneous technology stacks, persistence backends, application observability and load generation capabilities.

| Component                               | Technology           | Description                    |
| --------------------------------------- | -------------------- | ------------------------------ |
| [UI](./src/ui/)                         | Java / Spring Boot   | Storefront user interface      |
| [Catalog](./src/catalog/)               | Go                   | Product catalog API            |
| [Cart](./src/cart/)                     | Java / Spring Boot   | Shopping cart API              |
| [Orders](./src/orders/)                 | Java / Spring Boot   | Order management API           |
| [Checkout](./src/checkout/)             | TypeScript / NestJS  | Checkout orchestration         |
| [Load Generator](./src/load-generator/) | Load testing tooling | Application traffic generation |

The application also provides:

- Multiple persistence backend options.
- Prometheus metrics and OpenTelemetry tracing.
- Docker Compose and Kubernetes deployment capabilities.
- Functional and end-to-end testing.
- Distributed tracing and load testing.
- Additional application features for experimentation.

See the [application features documentation](./docs/features.md) for additional information.

## Technology Stack

| Domain                              | Technology                    |
| ----------------------------------- | ----------------------------- |
| Cloud provider                      | Amazon Web Services           |
| Infrastructure as Code              | Terraform                     |
| Container orchestration             | Amazon EKS / Kubernetes       |
| Container runtime and builds        | Docker / Buildx               |
| Build orchestration                 | Nx                            |
| Continuous integration              | GitHub Actions                |
| Container registry                  | Amazon ECR                    |
| Continuous delivery                 | Argo CD                       |
| Application packaging               | Helm                          |
| Application ingress                 | AWS Load Balancer Controller  |
| TLS                                 | AWS Certificate Manager       |
| Cloud authentication                | GitHub Actions OIDC / AWS IAM |
| Static application security testing | Semgrep                       |
| Software composition analysis       | Trivy                         |
| Secrets detection                   | Gitleaks                      |
| Container vulnerability scanning    | Trivy                         |
| Software component inventory        | CycloneDX SBOM                |
| Application observability           | Prometheus / OpenTelemetry    |

The technology stack includes both existing upstream capabilities and planned integrations.

## DevSecOps Lifecycle

The project follows a source-to-runtime security model.

### Continuous Integration

Pull requests automatically trigger incremental application validation using GitHub Actions and Nx.

The CI architecture includes:

- Semantic pull request validation.
- Repository formatting and linting checks.
- Application builds.
- Unit and integration testing.
- Container build validation.
- Optional full application baseline validation.

Dedicated security workflows will introduce:

- Static Application Security Testing (SAST).
- Software Composition Analysis (SCA).
- Secrets detection.

### Artifact Delivery

The target artifact delivery pipeline will:

1. Build container images from application source code.
2. Scan container images for known vulnerabilities.
3. Generate Software Bills of Materials (SBOMs).
4. Publish validated images to private Amazon ECR repositories.
5. Associate container images with their source Git commit.
6. Update the GitOps desired state.

### Continuous Deployment

Argo CD will reconcile the desired application state with the workloads running on Amazon EKS.

Application deployment will reuse existing Helm charts and introduce environment-specific configuration where required.

## Disposable Infrastructure

The infrastructure lifecycle is designed to support temporary security experimentation environments.

The target lifecycle consists of:

```mermaid
flowchart LR
    A[Provision] --> B[Deploy]
    B --> C[Validate]
    C --> D[Experiment]
    D --> E[Destroy]
    E -. Repeat .-> A
```

The project will distinguish between persistent foundational resources and disposable workload infrastructure.

| Persistent Foundation    | Disposable Environment             |
| ------------------------ | ---------------------------------- |
| Source code repositories | VPC and networking                 |
| Terraform remote state   | Amazon EKS cluster                 |
| GitHub OIDC federation   | Kubernetes worker nodes            |
| ECR repositories         | Application workloads              |
| DNS hosted zone          | Application load balancer          |
| TLS certificate          | Application DNS record             |
|                          | Environment-specific data services |

Infrastructure destruction will account for Kubernetes-managed AWS resources and their dependencies to minimize orphaned resources and unnecessary cloud costs.

## Security Scenarios

The environment is intended to support practical security engineering scenarios across the application and infrastructure lifecycle.

| Security Domain       | Example Scenarios                                                     |
| --------------------- | --------------------------------------------------------------------- |
| Application Security  | Source code vulnerabilities, dependency risks and exposed secrets     |
| Software Supply Chain | Container vulnerabilities, SBOM analysis and artifact traceability    |
| CSPM                  | Cloud infrastructure misconfigurations and security posture           |
| CIEM                  | Excessive permissions and cloud identity risks                        |
| Kubernetes Security   | Workload configuration, RBAC and network security                     |
| CWPP                  | Container and workload protection                                     |
| Runtime Security      | Process activity, network connections and anomalous workload behavior |
| DSPM                  | Data exposure and sensitive data discovery                            |
| SIEM / XDR            | Telemetry collection, detection, investigation and response           |
| Security as Code      | Automated security validation and policy enforcement                  |

Existing application functional tests, distributed tracing and load generation capabilities will be evaluated for generating realistic workload activity and security telemetry.

Specific security scenarios and their validation procedures will be documented as they are implemented.

## Repository Structure

```text
.
├── .github/
│   ├── actions/          # Reusable composite actions
│   └── workflows/        # CI/CD workflows
├── docs/
│   ├── adr/              # Architecture Decision Records
│   ├── images/           # Application diagrams and screenshots
│   └── upstream/         # Original upstream documentation
├── oss/                  # Open-source attribution tooling
├── samples/              # Application sample data
├── scripts/              # Automation and utility scripts
├── src/                  # Application source code
├── terraform/            # Infrastructure as Code
├── nx.json               # Build and task orchestration
└── README.md
```

The repository structure will evolve as infrastructure automation, security workflows and GitOps configuration are introduced.

## Engineering Approach

The project follows a progressive engineering methodology:

**Retain → Adapt → Remove → Introduce → Document**

Existing upstream capabilities are evaluated before introducing new implementation mechanisms.

Architectural decisions are documented through Architecture Decision Records (ADRs), while implementation procedures and validation results are recorded progressively.

The guiding principle is:

> Reuse application engineering. Build security engineering.

## Implementation Status

### Repository and Architecture

- [x] Establish upstream application baseline — v1.6.3.
- [x] Review repository structure and existing engineering mechanisms.
- [x] Define architectural decisions.
- [x] Remove upstream release automation.
- [x] Adapt end-to-end testing execution strategy.

### Continuous Integration

- [x] Validate local dependency installation.
- [x] Validate Nx project discovery and effective targets.
- [x] Adapt automatic pull request validation.
- [x] Introduce optional full application validation.
- [ ] Validate GitHub Actions execution.
- [ ] Validate full application builds and tests.
- [ ] Validate container builds.

### Software Supply Chain Security

- [ ] Introduce SAST workflow.
- [ ] Introduce SCA workflow.
- [ ] Introduce secrets scanning workflow.
- [ ] Introduce container vulnerability scanning.
- [ ] Introduce SBOM generation.
- [ ] Define security enforcement policies.

### Artifact Delivery

- [ ] Configure GitHub Actions OIDC federation with AWS.
- [ ] Provision private ECR repositories.
- [ ] Implement automated container publishing.
- [ ] Implement immutable artifact traceability.

### Infrastructure and GitOps

- [ ] Establish Terraform foundational resources.
- [ ] Provision AWS networking and Amazon EKS.
- [ ] Deploy Argo CD.
- [ ] Implement GitOps application delivery.
- [ ] Configure application ingress and HTTPS.
- [ ] Validate application deployment.
- [ ] Automate environment deployment and destruction.

### Security Validation

- [ ] Integrate cloud security monitoring.
- [ ] Integrate workload and runtime security.
- [ ] Integrate security telemetry and detection capabilities.
- [ ] Implement and document end-to-end security scenarios.

## Architecture Decision Records

| ADR                                                                | Decision                                         | Status   |
| ------------------------------------------------------------------ | ------------------------------------------------ | -------- |
| [ADR-0001](./docs/adr/0001-reuse-upstream-ci.md)                   | Reuse upstream application and CI mechanisms     | Accepted |
| [ADR-0002](./docs/adr/0002-continuous-integration-and-delivery.md) | Continuous Integration and Delivery Architecture | Accepted |

## Documentation

- [Architecture Decision Records](./docs/adr/)
- [Upstream Application Documentation](./docs/upstream/README.md)
- [Application Features](./docs/features.md)
- [Developer Guide](./DEVELOPER_GUIDE.md)

Deployment runbooks, security scenarios and validation procedures will be introduced progressively.

## Acknowledgements

This project builds upon the [AWS Retail Store Sample App](https://github.com/aws-containers/retail-store-sample-app).

The original application architecture, source code, testing mechanisms, Helm charts and associated engineering tooling provide the foundation for this security-focused project.

## License

This project is licensed under the [MIT-0 License](./LICENSE).

Original upstream licensing information and third-party dependency notices are preserved in the [upstream documentation](./docs/upstream/README.md) and associated attribution files.

**This project is intended for educational, research and security experimentation purposes only and is not intended for production use.**
