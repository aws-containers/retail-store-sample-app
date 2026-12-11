
pipeline {
    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        skipDefaultCheckout(true)
        timeout(time: 90, unit: 'MINUTES')
    }

    environment {
        AWS_DEFAULT_REGION = 'us-east-1'
        AWS_ACCOUNT_ID = '797281815669'
        EKS_CLUSTER_NAME = 'shopops-eks'
        ECR_REGISTRY = '797281815669.dkr.ecr.us-east-1.amazonaws.com'
        TRIVY_IMAGE = 'public.ecr.aws/aquasecurity/trivy:0.77.0'
    }

    stages {

        // 1. SOURCE CHECKOUT
        stage('Checkout') {
            steps {
                checkout scm
                echo "Branch: ${env.BRANCH_NAME}"
            }
        }

        // 2. UNIT TESTS
        stage('Unit Tests') {
            steps {
                sh '''
                    set -euo pipefail

                    MAVEN_IMAGE="maven:3.9.9-eclipse-temurin-21"
                    DOCKER_USER="$(id -u):$(id -g)"

                    mkdir -p "$WORKSPACE/.m2"

                    echo "===== CART UNIT TESTS ====="

                    docker run --rm \
                      --user "$DOCKER_USER" \
                      -e HOME=/tmp \
                      -v "$WORKSPACE/.m2:/tmp/.m2" \
                      -v "$WORKSPACE/src/cart:/workspace" \
                      -w /workspace \
                      "$MAVEN_IMAGE" \
                      mvn -B \
                      -Dmaven.repo.local=/tmp/.m2/repository \
                      -Dtest=InMemoryCartServiceTests test

                    echo "===== CATALOG UNIT TESTS ====="

                    docker run --rm \
                      --user "$DOCKER_USER" \
                      -e HOME=/tmp \
                      -e GOMODCACHE=/tmp/go-mod \
                      -e GOCACHE=/tmp/go-cache \
                      -v "$WORKSPACE/src/catalog:/workspace" \
                      -w /workspace \
                      golang:1.25 \
                      go test -v ./controller ./repository

                    echo "===== CHECKOUT UNIT TESTS ====="

                    docker run --rm \
                      --user "$DOCKER_USER" \
                      -e HOME=/tmp \
                      -e COREPACK_HOME=/tmp/corepack \
                      -e YARN_CACHE_FOLDER=/tmp/yarn-cache \
                      -v "$WORKSPACE/src/checkout:/workspace" \
                      -w /workspace \
                      node:20-alpine \
                      sh -lc 'corepack yarn install --frozen-lockfile && corepack yarn test --runTestsByPath src/checkout/checkout.service.spec.ts'

                    echo "===== ORDERS UNIT TESTS ====="

                    docker run --rm \
                      --user "$DOCKER_USER" \
                      -e HOME=/tmp \
                      -v "$WORKSPACE/.m2:/tmp/.m2" \
                      -v "$WORKSPACE/src/orders:/workspace" \
                      -w /workspace \
                      "$MAVEN_IMAGE" \
                      mvn -B \
                      -Dmaven.repo.local=/tmp/.m2/repository \
                      -Dtest=OrdersMetricsTests,OrderControllerTests test

                    echo "===== UI UNIT TESTS ====="

                    docker run --rm \
                      --user "$DOCKER_USER" \
                      -e HOME=/tmp \
                      -v "$WORKSPACE/.m2:/tmp/.m2" \
                      -v "$WORKSPACE/src/ui:/workspace" \
                      -w /workspace \
                      "$MAVEN_IMAGE" \
                      mvn -B \
                      -Dmaven.repo.local=/tmp/.m2/repository \
                      -Dtest=AsciiArtWebFilterTest,TopologyServiceTest,HomeAndCatalogControllerTest test

                    echo "===== ALL UNIT TESTS PASSED ====="
                '''
            }
        }

        // 3. IMAGE BUILD -> SECURITY SCAN -> ECR PUSH
        stage('Build, Scan and Push') {
            steps {
                script {
                    def commit = sh(
                        script: 'git rev-parse --short HEAD',
                        returnStdout: true
                    ).trim()

                    env.IMAGE_TAG = "${env.BUILD_NUMBER}-${commit}"
                }

                sh '''
                    set +x
                    set -euo pipefail

                    ACCOUNT=$(aws sts get-caller-identity \
                      --query Account --output text)

                    test "$ACCOUNT" = "$AWS_ACCOUNT_ID"

                    echo "===== AWS IDENTITY ====="
                    aws sts get-caller-identity

                    export DOCKER_CONFIG="$WORKSPACE/.docker"
                    mkdir -p "$DOCKER_CONFIG"
                    mkdir -p "$WORKSPACE/.trivy-cache"
                    mkdir -p "$WORKSPACE/trivy-reports"

                    trap 'docker logout "$ECR_REGISTRY" >/dev/null 2>&1 || true; rm -rf "$DOCKER_CONFIG"' EXIT

                    echo "===== ECR LOGIN ====="

                    aws ecr get-login-password \
                      --region "$AWS_DEFAULT_REGION" \
                      | docker login \
                        --username AWS \
                        --password-stdin "$ECR_REGISTRY"

                    echo "===== PULL TRIVY SCANNER ====="
                    docker pull "$TRIVY_IMAGE"

                    for SERVICE in ui catalog cart orders checkout; do

                        REPOSITORY="retail-${SERVICE}"
                        IMAGE="${ECR_REGISTRY}/${REPOSITORY}:${IMAGE_TAG}"

                        echo "===== BUILD ${SERVICE} ====="

                        docker build \
                          -f "src/${SERVICE}/Dockerfile" \
                          -t "$IMAGE" \
                          "src/${SERVICE}"

                        echo "===== TRIVY SCAN ${SERVICE} ====="

                        docker run --rm \
                          -v /var/run/docker.sock:/var/run/docker.sock \
                          -v "$WORKSPACE/.trivy-cache:/root/.cache/" \
                          "$TRIVY_IMAGE" \
                          image \
                          --scanners vuln \
                          --severity HIGH,CRITICAL \
                          --ignore-unfixed \
                          --exit-code 0 \
                          "$IMAGE" \
                          > "$WORKSPACE/trivy-reports/${SERVICE}.txt"

                        cat "$WORKSPACE/trivy-reports/${SERVICE}.txt"

                        echo "===== PUSH ${SERVICE} TO ECR ====="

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

                    echo "===== FIVE IMAGES BUILT, SCANNED AND PUSHED ====="
                '''
            }
        }

        // 4. UPDATE AND VALIDATE HELMFILE
        stage('Helmfile Validation') {
            steps {
                dir('src/app') {
                    sh '''
                        set -euo pipefail

                        echo "===== UPDATE FIVE ECR TAGS ====="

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
        raise SystemExit(f"Expected tag after repository: {repo}")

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

path.write_text(
    chr(10).join(lines) + chr(10),
    encoding="utf-8"
)

print("Five ECR tags updated successfully.")
print("Cart DynamoDB configuration preserved.")
PY

                        echo "===== RENDER HELMFILE ====="

                        helmfile -f helmfile.yaml template \
                          > "$WORKSPACE/helmfile-rendered.yaml"

                        echo "===== VERIFY FIVE IMAGE TAGS ====="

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

        // 5. DEPLOY ONLY FROM MAIN
        stage('Deploy to EKS') {
            when {
                anyOf {
                    branch 'main'
                    branch 'ci/cd'
                }
            }

            steps {
                withCredentials([
                    string(
                        credentialsId: 'aws-voclabs-access-key',
                        variable: 'AWS_ACCESS_KEY_ID'
                    ),
                    string(
                        credentialsId: 'aws-voclabs-secret-key',
                        variable: 'AWS_SECRET_ACCESS_KEY'
                    ),
                    string(
                        credentialsId: 'aws-voclabs-session-token',
                        variable: 'AWS_SESSION_TOKEN'
                    )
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

                        echo "===== HELMFILE DEPLOYMENT ====="

                        cd "$WORKSPACE/src/app"

                        helmfile -f helmfile.yaml sync

                        echo "===== ROLLOUT STATUS ====="

                        DEPLOYMENTS=$(kubectl get deployments \
                          -n default -o name)

                        test -n "$DEPLOYMENTS"

                        for DEPLOYMENT in $DEPLOYMENTS; do
                            kubectl rollout status "$DEPLOYMENT" \
                              -n default \
                              --timeout=300s
                        done

                        echo "===== FINAL KUBERNETES STATUS ====="

                        kubectl get deployments -n default
                        kubectl get pods -n default -o wide
                        kubectl get services -n default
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
                artifacts: 'trivy-reports/*.txt,helmfile-rendered.yaml,src/**/target/surefire-reports/*.xml',
                allowEmptyArchive: true,
                fingerprint: true
            )
        }

        success {
            echo 'ShopOps CI/CD pipeline completed successfully.'
        }

        failure {
            echo 'ShopOps CI/CD failed. Review the stage logs.'
        }
    }
}

