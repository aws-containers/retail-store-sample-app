#!/usr/bin/env bash
# S2-M07: ordered teardown + verification. Safe to re-run on an already-clean account.
# Order matters: Kubernetes creates AWS resources Terraform does not know about
# (load balancers from Services, EBS volumes from PVCs). Delete them first,
# otherwise `terraform destroy` hangs on the VPC and they keep billing.
set -uo pipefail

REGION="${AWS_REGION:-us-east-1}"
CLUSTER="${CLUSTER_NAME:-eks-shopops}"
TF_DIR="${TF_DIR:-terraform/envs/lab}"
export AWS_DEFAULT_REGION="$REGION"
FAILED=0

log()  { printf '\n==> %s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }

# Treat "", "None" and whitespace as empty AWS CLI text output.
is_empty() { local v; v="$(echo "$1" | tr -d '[:space:]')"; [[ -z "$v" || "$v" == "None" ]]; }

lb_names() {
  { aws elb   describe-load-balancers --query 'LoadBalancerDescriptions[].LoadBalancerName' --output text 2>/dev/null
    aws elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName' --output text 2>/dev/null; } || true
}
available_volumes() {
  aws ec2 describe-volumes --filters Name=status,Values=available --query 'Volumes[].VolumeId' --output text 2>/dev/null || true
}
wait_until_empty() {  # wait_until_empty <label> <function> <max_seconds>
  local label="$1" fn="$2" max="$3" waited=0 out
  while true; do
    out="$($fn)"
    if is_empty "$out"; then echo "$label: none left"; return 0; fi
    if (( waited >= max )); then warn "$label still present after ${max}s: $out"; return 1; fi
    echo "waiting for $label to disappear ($out) ..."; sleep 15; waited=$((waited + 15))
  done
}

log "0. Checking AWS credentials"
if ! aws sts get-caller-identity --query Account --output text >/dev/null 2>&1; then
  echo "ERROR: AWS credentials missing or expired. Refresh ~/.aws/credentials and retry." >&2
  exit 1
fi

log "1. Kubernetes resources that create AWS resources"
CLUSTER_STATUS="$(aws eks describe-cluster --name "$CLUSTER" --query cluster.status --output text 2>/dev/null || true)"
if [[ -z "$CLUSTER_STATUS" || "$CLUSTER_STATUS" == "None" ]]; then
  echo "Cluster $CLUSTER does not exist: skipping Kubernetes cleanup."
elif ! aws eks update-kubeconfig --name "$CLUSTER" --region "$REGION" >/dev/null 2>&1 \
     || ! kubectl get ns >/dev/null 2>&1; then
  warn "Cluster exists ($CLUSTER_STATUS) but kubectl cannot reach it: skipping Kubernetes cleanup."
  warn "If a LoadBalancer or PVC exists, delete it by hand before destroy."
else
  kubectl delete svc --all -n retail --ignore-not-found --timeout=120s || true
  # Any other LoadBalancer Service (e.g. Grafana exposed later)
  kubectl get svc -A --no-headers 2>/dev/null | awk '$3=="LoadBalancer"{print $1" "$2}' | \
    while read -r ns name; do kubectl delete svc "$name" -n "$ns" --ignore-not-found --timeout=120s || true; done

  if command -v helm >/dev/null 2>&1; then
    helm uninstall monitoring -n monitoring 2>/dev/null || echo "helm release 'monitoring' not found (ok)"
  else
    warn "helm not installed: skipping helm uninstall"
  fi
  kubectl delete pvc --all -n monitoring --ignore-not-found --timeout=120s || true
  kubectl delete pvc --all -n retail     --ignore-not-found --timeout=120s || true
fi

log "2. Waiting for load balancers and PVC-backed EBS volumes to be gone"
wait_until_empty "load balancers" lb_names 600 || FAILED=1
# CSI deletes the volumes of deleted PVCs asynchronously; this needs the cluster alive.
wait_until_empty "available EBS volumes" available_volumes 300 || warn "continuing; verification will report leftovers"

log "3. terraform destroy"
if ! terraform -chdir="$TF_DIR" destroy -auto-approve; then
  warn "terraform destroy failed. Re-run 'make down' after fixing the error above."
  FAILED=1
fi

log "4. Verification (every line must be empty)"
check() {  # check <label> <command...>
  local label="$1"; shift
  local out; out="$("$@" 2>&1 || true)"
  if is_empty "$out"; then printf '  OK    %s\n' "$label"
  else printf '  LEFT  %s -> %s\n' "$label" "$out"; FAILED=1; fi
}
check "eks clusters"        aws eks list-clusters --query clusters --output text
check "classic ELBs"        aws elb describe-load-balancers --query 'LoadBalancerDescriptions[].LoadBalancerName' --output text
check "elbv2 (ALB/NLB)"     aws elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName' --output text
check "running instances"   aws ec2 describe-instances --filters Name=instance-state-name,Values=running,pending --query 'Reservations[].Instances[].InstanceId' --output text
check "available volumes"   aws ec2 describe-volumes --filters Name=status,Values=available --query 'Volumes[].VolumeId' --output text
check "NAT gateways"        aws ec2 describe-nat-gateways --filter Name=state,Values=available,pending --query 'NatGateways[].NatGatewayId' --output text
check "ECR repositories"    aws ecr describe-repositories --query 'repositories[].repositoryName' --output text
check "shopops DynamoDB"    aws dynamodb list-tables --query "TableNames[?starts_with(@, 'shopops-') && !starts_with(@, 'shopops-tflock')]" --output text
ACCOUNT="$(aws sts get-caller-identity --query Account --output text)"
if aws s3api head-bucket --bucket "shopops-incidents-$ACCOUNT" >/dev/null 2>&1; then
  printf '  LEFT  incident bucket shopops-incidents-%s\n' "$ACCOUNT"; FAILED=1
else
  printf '  OK    incident bucket\n'
fi
echo "  (kept on purpose: shopops-tfstate-$ACCOUNT and shopops-tflock)"

if (( FAILED )); then
  echo; echo "CLEANUP INCOMPLETE: fix the lines above, then run 'make down' again."; exit 1
fi
echo; echo "CLEAN: nothing left running. Now check the Learner Lab budget meter and post it in the team chat."