#!/usr/bin/env bash
set -euo pipefail

CLUSTER_NAME="${1:-eks-shopops}"
REGION="${2:-us-east-1}"

echo "==> 1. Updating kubeconfig for $CLUSTER_NAME..."
aws eks update-kubeconfig --name "$CLUSTER_NAME" --region "$REGION"

echo "==> 2. Creating namespaces (retail, monitoring)..."
kubectl create namespace retail --dry-run=client -o yaml | kubectl apply -f -
kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -

echo "==> 3. Installing Kubernetes Metrics Server (for HPA)..."
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

echo "==> 4. Applying gp3 StorageClass..."
kubectl apply -f monitoring/gp3-storageclass.yaml

echo "==> 5. Deploying ShopOps microservices to 'retail'..."
kubectl apply -n retail -f k8s/base/retail-app.yaml

echo "==> 6. Installing Prometheus & Grafana stack..."
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts 2>/dev/null || true
helm repo update
helm upgrade --install prometheus prometheus-community/kube-prometheus-stack \
  --namespace monitoring \
  -f monitoring/values-prometheus.yaml

echo "==> 7. Applying ServiceMonitor and HorizontalPodAutoscalers..."
kubectl apply -f monitoring/retail-servicemonitor.yaml
kubectl apply -f k8s/autoscaling/retail-hpa.yaml

echo "==> Deployment complete! Checking pod status..."
kubectl get pods -n retail
kubectl get hpa -n retail
