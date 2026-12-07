#!/usr/bin/env bash
# S3-M05: smoke test of the retail store. Exit 0 if every check passes, 1 otherwise.
set -uo pipefail

NAMESPACE="${NAMESPACE:-retail}"
TABLE="${CARTS_TABLE:-shopops-carts}"
FAILED=0

pass() { printf '  PASS  %s\n' "$1"; }
fail() { printf '  FAIL  %s\n' "$1"; FAILED=1; }

check_url() {  # check_url <label> <url>
  local label="$1" url="$2" code
  code="$(curl -sL -o /dev/null -w '%{http_code}' --max-time 15 "$url" || true)"
  if [[ "$code" == "200" ]]; then pass "$label ($url) -> 200"
  else fail "$label ($url) -> ${code:-no response}"; fi
}

echo "==> 1. Pods in namespace $NAMESPACE"
POD_COUNT="$(kubectl get pods -n "$NAMESPACE" --no-headers 2>/dev/null | wc -l | tr -d ' ')"
NOT_READY="$(kubectl get pods -n "$NAMESPACE" --no-headers 2>/dev/null \
  | awk '{split($2,a,"/"); if ($3!="Running" || a[1]!=a[2]) print $1}')"
if [[ "$POD_COUNT" -eq 0 ]]; then
  fail "no pods found (cluster not reachable?)"
elif [[ -n "$NOT_READY" ]]; then
  fail "pods not ready: $NOT_READY"
else
  pass "all $POD_COUNT pods Running and Ready"
fi

echo "==> 2. Store pages through the load balancer"
HOST="$(kubectl get svc ui -n "$NAMESPACE" -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null)"
if [[ -z "$HOST" ]]; then
  fail "ui load balancer hostname not found"
else
  check_url "home page" "http://$HOST/"
  check_url "catalog page" "http://$HOST/catalog"
fi

echo "==> 3. DynamoDB table $TABLE"
STATUS="$(aws dynamodb describe-table --table-name "$TABLE" --query Table.TableStatus --output text 2>/dev/null || true)"
if [[ "$STATUS" == "ACTIVE" ]]; then
  pass "table $TABLE is ACTIVE"
else
  fail "table $TABLE not reachable (status: ${STATUS:-none})"
fi

echo
if (( FAILED )); then
  echo "SMOKE TEST: FAIL"
  exit 1
fi
echo "SMOKE TEST: PASS"
