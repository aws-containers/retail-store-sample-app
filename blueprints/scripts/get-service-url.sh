#!/usr/bin/env bash
#
# Usage: get-service-url.sh <namespace> <service> <port>
# Waits up to 10 minutes for a LoadBalancer address and exports it as `url`.
# Falls back to the in-cluster DNS name when the service has no external address.

set -euo pipefail

namespace="$1"
service="$2"
port="$3"

host=""
for _ in $(seq 1 60); do
  host=$(kubectl get service "$service" -n "$namespace" \
    -o jsonpath='{.status.loadBalancer.ingress[0].hostname}{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || true)
  [ -n "$host" ] && break
  type=$(kubectl get service "$service" -n "$namespace" -o jsonpath='{.spec.type}')
  [ "$type" != "LoadBalancer" ] && break
  sleep 10
done

if [ -z "$host" ]; then
  host="${service}.${namespace}.svc.cluster.local"
fi

if [ "$port" = "80" ]; then
  url="http://${host}"
else
  url="http://${host}:${port}"
fi

export url
echo "url=${url}"
