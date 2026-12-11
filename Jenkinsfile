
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
import re
import sys
from pathlib import Path

tag, registry = sys.argv[1], sys.argv[2]
path = Path("helmfile.yaml")
text = path.read_text(encoding="utf-8")

services = [
    "retail-ui",
    "retail-catalog",
    "retail-cart",
    "retail-orders",
    "retail-checkout",
]

for repo in services:
    pattern = re.compile(
        r"(repository:\\s*" + re.escape(registry) + "/" +
        re.escape(repo) + r"\\s*\\n\\s*tag:\\s*)[\\"'][^\\"']+[\\"']"
    )

    text, count = pattern.subn(
        lambda match: match.group(1) + '"' + tag + '"',
        text,
        count=1
    )

    if count != 1:
        raise SystemExit("Could not update image tag for " + repo)

if not re.search(
    r"provider:\\s*dynamodb\\s+dynamodb:\\s*create:\\s*false",
    text
):
    raise SystemExit("Cart DynamoDB configuration is missing or changed")

path.write_text(text, encoding="utf-8")
print("Five ECR tags updated; Cart DynamoDB preserved.")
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
