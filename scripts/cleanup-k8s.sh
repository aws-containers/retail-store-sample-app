#!/usr/bin/env bash
set -euo pipefail

echo "==> 1. Deleting HPAs and ServiceMonitors..."
kubectl delete -f k8s/autoscaling/retail-hpa.yaml --ignore-not-found=true
kubectl delete -f monitoring/retail-servicemonitor.yaml --ignore-not-found=true

echo "==> 2. Deleting retail microservices (releases UI LoadBalancer)..."
kubectl delete -n retail -f k8s/base/retail-app.yaml --ignore-not-found=true

echo "==> 3. Uninstalling Prometheus & Grafana Helm release..."
helm uninstall prometheus -n monitoring 2>/dev/null || true

echo "==> 4. Deleting PersistentVolumeClaims so AWS EBS gp3 volumes are released..."
kubectl delete pvc --all -n retail --ignore-not-found=true
kubectl delete pvc --all -n monitoring --ignore-not-found=true

echo "==> Kubernetes cleanup finished. Safe for Dev A to run 'terraform destroy'."
