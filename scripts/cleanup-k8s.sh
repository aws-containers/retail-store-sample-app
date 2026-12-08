#!/usr/bin/env bash
set -euo pipefail

CLUSTER_NAME="${1:-eks-shopops}"
AWS_REGION="${2:-us-east-1}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TF_DIR="${REPO_ROOT}/terraform"

echo "==> 1. Deleting Kubernetes workloads, HPAs, ServiceMonitors, and metrics-server..."
if aws eks describe-cluster --name "${CLUSTER_NAME}" --region "${AWS_REGION}" >/dev/null 2>&1; then
  aws eks update-kubeconfig --name "${CLUSTER_NAME}" --region "${AWS_REGION}" >/dev/null

  kubectl delete -f "${REPO_ROOT}/k8s/autoscaling/retail-hpa.yaml" --ignore-not-found=true
  kubectl delete -f "${REPO_ROOT}/monitoring/retail-servicemonitor.yaml" --ignore-not-found=true
  kubectl delete -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml --ignore-not-found=true 2>/dev/null || true

  echo "==> 2. Deleting retail microservices (releases UI LoadBalancer)..."
  kubectl delete -n retail -f "${REPO_ROOT}/k8s/base/retail-app.yaml" --ignore-not-found=true

  echo "==> 3. Uninstalling Prometheus & Grafana Helm release (releases Grafana LoadBalancer)..."
  helm uninstall prometheus -n monitoring 2>/dev/null || true

  echo "==> 4. Deleting PersistentVolumeClaims, namespaces, and gp3 StorageClass..."
  kubectl delete pvc --all -n retail --ignore-not-found=true
  kubectl delete pvc --all -n monitoring --ignore-not-found=true
  kubectl delete namespace retail monitoring --ignore-not-found=true --wait=true
  kubectl delete -f "${REPO_ROOT}/k8s/storage/gp3-storageclass.yaml" --ignore-not-found=true

  echo "==> 5. Waiting 15s for AWS ELBs and EBS volumes to detach..."
  sleep 15
else
  echo "    Cluster '${CLUSTER_NAME}' not found in ${AWS_REGION}; skipping kubectl cleanup."
fi

echo "==> 6. Purging any pushed container images from ECR so repositories destroy cleanly..."
for repo in ui catalog cart orders checkout; do
  IMAGE_IDS=$(aws ecr list-images --repository-name "${repo}" --region "${AWS_REGION}" --query 'imageIds[*]' --output json 2>/dev/null || echo "[]")
  if [ "${IMAGE_IDS}" != "[]" ] && [ -n "${IMAGE_IDS}" ]; then
    aws ecr batch-delete-image --repository-name "${repo}" --region "${AWS_REGION}" --image-ids "${IMAGE_IDS}" >/dev/null
    echo "    Cleared images in ECR repository: ${repo}"
  fi
done

echo "==> 7. Destroying all Terraform-managed AWS infrastructure..."
MY_IP=$(curl -s ifconfig.me || echo "0.0.0.0")
cd "${TF_DIR}"
terraform destroy -auto-approve \
  -var="aws_region=${AWS_REGION}" \
  -var="eks_api_public_access_cidrs=[\"${MY_IP}/32\"]"

echo "==> Full teardown complete! You can now click 'End Lab' in AWS Academy."
