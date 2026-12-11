
pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        skipDefaultCheckout(true)
        timeout(time: 60, unit: 'MINUTES')
    }

    environment {
        AWS_DEFAULT_REGION = 'us-east-1'
        AWS_ACCOUNT_ID = '797281815669'
        EKS_CLUSTER_NAME = 'shopops-eks'
        ECR_REGISTRY = '797281815669.dkr.ecr.us-east-1.amazonaws.com'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }
    
        stage('Unit Tests') {
            steps {
                sh '''
                    set -euo pipefail

                    mkdir -p "$WORKSPACE/.m2"

                    echo "===== CART UNIT TESTS ====="
                    docker run --rm \
                      --user "$(id -u):$(id -g)" \
                      -e HOME=/tmp \
                      -v "$WORKSPACE/.m2:/tmp/m2" \
                      -v "$WORKSPACE/src/cart:/workspace" \
                      -w /workspace \
                      --entrypoint sh \
                      maven:3.9.9-eclipse-temurin-21 \
                      -lc 'mvn -B -Dmaven.repo.local=/tmp/m2/repository -Dtest=InMemoryCartServiceTests test'

                    echo "===== CATALOG UNIT TESTS ====="
                    docker run --rm \
                      -v "$WORKSPACE/src/catalog:/workspace" \
                      -w /workspace \
                      --entrypoint sh \
                      golang:1.24 \
                      -lc 'go test ./controller ./repository'

                    echo "===== CHECKOUT UNIT TESTS ====="
                    docker run --rm \
                      -v "$WORKSPACE/src/checkout:/workspace" \
                      -w /workspace \
                      --entrypoint sh \
                      node:20-alpine \
                      -lc 'yarn install --frozen-lockfile && yarn test --runTestsByPath src/checkout/checkout.service.spec.ts'

                    echo "===== ORDERS UNIT TESTS ====="
                    docker run --rm \
                      --user "$(id -u):$(id -g)" \
                      -e HOME=/tmp \
                      -v "$WORKSPACE/.m2:/tmp/m2" \
                      -v "$WORKSPACE/src/orders:/workspace" \
                      -w /workspace \
                      --entrypoint sh \
                      maven:3.9.9-eclipse-temurin-21 \
                      -lc 'mvn -B -Dmaven.repo.local=/tmp/m2/repository -Dtest=OrderControllerTests test'

                    echo "===== UI UNIT TESTS ====="
                    docker run --rm \
                      --user "$(id -u):$(id -g)" \
                      -e HOME=/tmp \
                      -v "$WORKSPACE/.m2:/tmp/m2" \
                      -v "$WORKSPACE/src/ui:/workspace" \
                      -w /workspace \
                      --entrypoint sh \
                      maven:3.9.9-eclipse-temurin-21 \
                      -lc 'mvn -B -Dmaven.repo.local=/tmp/m2/repository -Dtest=AsciiArtWebFilterTest,TopologyServiceTest,HomeAndCatalogControllerTest test'

                    echo "===== ALL UNIT TESTS PASSED ====="
                '''
            }
        }


        stage('Prepare Image Tag') {
            steps {
                script {
                    def commit = sh(
                        script: 'git rev-parse --short HEAD',
                        returnStdout: true
                    ).trim()

                    env.IMAGE_TAG = "${env.BUILD_NUMBER}-${commit}"
                }

                echo "Image tag: ${env.IMAGE_TAG}"
            }
        }

        stage('Build and Push Five Images') {
            steps {
                sh '''
                    set +x
                    set -euo pipefail

                    echo "===== AWS IDENTITY FOR ECR ====="
                    aws sts get-caller-identity

                    echo "===== ECR LOGIN ====="
                    aws ecr get-login-password \
                      --region "$AWS_DEFAULT_REGION" \
                      | docker login \
                        --username AWS \
                        --password-stdin "$ECR_REGISTRY"

                    for SERVICE in ui catalog cart orders checkout; do
                        REPOSITORY="retail-${SERVICE}"
                        IMAGE="${ECR_REGISTRY}/${REPOSITORY}:${IMAGE_TAG}"

                        echo "===== BUILD $SERVICE ====="

                        test -f "src/${SERVICE}/Dockerfile"

                        docker build \
                          -f "src/${SERVICE}/Dockerfile" \
                          -t "$IMAGE" \
                          "src/${SERVICE}"

                        echo "===== PUSH $SERVICE ====="
                        docker push "$IMAGE"

                        aws ecr describe-images \
                          --repository-name "$REPOSITORY" \
                          --image-ids "imageTag=${IMAGE_TAG}" \
                          --region "$AWS_DEFAULT_REGION" \
                          --query 'imageDetails[0].imageDigest' \
                          --output text

                        docker image rm "$IMAGE" || true
                    done

                    docker logout "$ECR_REGISTRY"

                    echo "===== FIVE IMAGES PUSHED ====="
                '''
            }
        }

        stage('Update and Validate Helmfile') {
            steps {
                dir('src/app') {
                    sh '''
                        set -euo pipefail

                        python3 - "$IMAGE_TAG" "$ECR_REGISTRY" <<'PY'

import sys
from pathlib import Path

tag, registry = sys.argv[1], sys.argv[2]
path = Path("helmfile.yaml")
lines = path.read_text(encoding="utf-8").splitlines()

services = ["ui", "catalog", "cart", "orders", "checkout"]

for service in services:
    repo = f"retail-{service}"
    target = f"repository: {registry}/{repo}"

    matches = [
        i for i, line in enumerate(lines)
        if line.strip() == target
    ]

    if len(matches) != 1:
        raise SystemExit(
            f"Expected one repository entry for {repo}, found {len(matches)}"
        )

    index = matches[0]

    if index + 1 >= len(lines):
        raise SystemExit(f"Missing tag for {repo}")

    next_line = lines[index + 1]
    stripped = next_line.lstrip()

    if not stripped.startswith("tag:"):
        raise SystemExit(f"Expected tag immediately after repository: {repo}")

    indentation = next_line[:len(next_line) - len(stripped)]
    lines[index + 1] = indentation + f'tag: "{tag}"'

normalized = [line.strip() for line in lines]

dynamodb_ok = any(
    normalized[i:i+3] == [
        "provider: dynamodb",
        "dynamodb:",
        "create: false"
    ]
    for i in range(len(normalized) - 2)
)

if not dynamodb_ok:
    raise SystemExit("Cart DynamoDB configuration is missing or changed")

path.write_text(chr(10).join(lines) + chr(10), encoding="utf-8")

print("Five ECR image tags updated successfully.")
print("Cart DynamoDB configuration preserved.")
PY

                        echo "===== RENDER HELMFILE ====="

                        helmfile -f helmfile.yaml template \
                          > "$WORKSPACE/helmfile-rendered.yaml"

                        for SERVICE in ui catalog cart orders checkout; do
                            IMAGE="${ECR_REGISTRY}/retail-${SERVICE}:${IMAGE_TAG}"

                            grep -Fq "$IMAGE" \
                              "$WORKSPACE/helmfile-rendered.yaml"

                            echo "VERIFIED: $IMAGE"
                        done

                        echo "===== HELMFILE VALIDATION SUCCESS ====="
                    '''
                }
            }
        }

        stage('Deploy to EKS') {
             when {
                   branch 'main'
            }
            steps {
                withCredentials([
                    string(credentialsId: 'aws-voclabs-access-key',
                           variable: 'AWS_ACCESS_KEY_ID'),
                    string(credentialsId: 'aws-voclabs-secret-key',
                           variable: 'AWS_SECRET_ACCESS_KEY'),
                    string(credentialsId: 'aws-voclabs-session-token',
                           variable: 'AWS_SESSION_TOKEN')
                ]) {
                    sh '''
                        set +x
                        set -euo pipefail

                        export KUBECONFIG="$WORKSPACE/.kube/voclabs-config"
                        mkdir -p "$WORKSPACE/.kube"

                        echo "===== AWS DEPLOYMENT IDENTITY ====="
                        aws sts get-caller-identity

                        echo "===== CONNECT TO EKS ====="
                        aws eks update-kubeconfig \
                          --region "$AWS_DEFAULT_REGION" \
                          --name "$EKS_CLUSTER_NAME" \
                          --kubeconfig "$KUBECONFIG"

                        kubectl get nodes

                        echo "===== HELMFILE SYNC ====="
                        cd src/app
                        helmfile -f helmfile.yaml sync

                        echo "===== DEPLOYMENT STATUS ====="
                        kubectl get deployments -n default
                        kubectl get pods -n default -o wide
                        helm list -n default

                        echo "===== DEPLOYMENT SUCCESS ====="
                    '''
                }
            }
        }
    }

    post {
        always {
            archiveArtifacts(
                artifacts: 'helmfile-rendered.yaml',
                allowEmptyArchive: true,
                fingerprint: true
            )
        }

        success {
            echo 'ShopOps CI/CD completed successfully.'
        }

        failure {
            echo 'ShopOps CI/CD failed. Check the stage logs.'
        }
    }
}
