#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-help}"

case "$MODE" in
  chaos)
    echo "==> [Chaos Test] Deleting one 'catalog' pod to verify self-healing..."
    POD=$(kubectl get pods -n retail -l app.kubernetes.io/name=catalog -o jsonpath='{.items[0].metadata.name}')
    kubectl delete pod "$POD" -n retail
    echo "==> Watching pods recover..."
    kubectl get pods -n retail -l app.kubernetes.io/name=catalog -w
    ;;
  load)
    echo "==> [Load Test] Starting temporary HTTP load generator against ui & catalog..."
    kubectl run load-generator -n retail --image=busybox:1.36 --restart=Never -- /bin/sh -c \
      "while true; do wget -q -O- http://ui.retail.svc.cluster.local/ > /dev/null; wget -q -O- http://catalog.retail.svc.cluster.local/catalogue > /dev/null; done"
    echo "==> Load generator running. Watch HPA scale up with: kubectl get hpa -n retail -w"
    echo "==> Run './scripts/test-resilience.sh stop-load' when finished."
    ;;
  stop-load)
    echo "==> Stopping load generator..."
    kubectl delete pod load-generator -n retail --ignore-not-found=true
    ;;
  *)
    echo "Usage: $0 {chaos|load|stop-load}"
    exit 1
    ;;
esac
