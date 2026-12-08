#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
CLUSTER_NAME="${EKS_CLUSTER_NAME:-eks-shopops}"
AWS_REGION="${AWS_REGION:?Set AWS_REGION to the region containing this stack.}"
EXPECTED_AWS_ACCOUNT_ID="${EXPECTED_AWS_ACCOUNT_ID:?Set EXPECTED_AWS_ACCOUNT_ID to the account you intend to clean up.}"
EXPECTED_CONFIRMATION="destroy-${CLUSTER_NAME}"

if [[ "${1:-}" != "$EXPECTED_CONFIRMATION" ]]; then
  printf 'Refusing teardown. Re-run as: %s %s\n' "$0" "$EXPECTED_CONFIRMATION" >&2
  exit 2
fi

for command in aws kubectl helm terraform; do
  command -v "$command" >/dev/null 2>&1 || {
    printf 'Required command not found: %s\n' "$command" >&2
    exit 1
  }
done

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
if [[ "$ACCOUNT_ID" != "$EXPECTED_AWS_ACCOUNT_ID" ]]; then
  printf 'AWS account mismatch: expected %s, got %s\n' "$EXPECTED_AWS_ACCOUNT_ID" "$ACCOUNT_ID" >&2
  exit 1
fi

TERRAFORM_DIR="$ROOT_DIR/terraform"
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"
CURRENT_CONTEXT="$(kubectl config current-context)"
if [[ "$CURRENT_CONTEXT" != *"$CLUSTER_NAME"* ]]; then
  printf 'Kubernetes context does not match %s: %s\n' "$CLUSTER_NAME" "$CURRENT_CONTEXT" >&2
  exit 1
fi

helm uninstall prometheus --namespace monitoring --ignore-not-found
kubectl delete service --all --namespace retail --ignore-not-found=true
kubectl delete service --all --namespace monitoring --ignore-not-found=true
kubectl delete pvc --all --namespace retail --ignore-not-found=true
kubectl delete pvc --all --namespace monitoring --ignore-not-found=true

terraform -chdir="$TERRAFORM_DIR" destroy -var-file=terraform.tfvars -auto-approve
