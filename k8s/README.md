# Kubernetes manifests (retail store)

## Upstream manifest
- Source: https://github.com/aws-containers/retail-store-sample-app
- Release tag: **v1.6.3** (file `kubernetes.yaml`)
- Saved unchanged as `base/upstream-kubernetes.yaml`, so the cluster content is reproducible.

## How kustomize is used
- `namespace.yaml` creates the namespace `retail`.
- `kustomization.yaml` sets `namespace: retail` on every object of the upstream file, without editing it.
- Render without deploying: `kubectl kustomize k8s/`
- Deploy (S3-M02): `kubectl apply -k k8s/`

## Objects created by the upstream manifest (33)

| Kind | Count |
|---|---|
| Deployment | 7 |
| StatefulSet | 3 |
| Service | 10 |
| ConfigMap | 5 |
| Secret | 3 |
| ServiceAccount | 5 |

**Deployments:** catalog, carts, carts-dynamodb, orders, checkout, checkout-redis, ui.

**StatefulSets:** catalog-mysql, orders-postgresql, orders-rabbitmq.

**Databases and caches running in the cluster:**
- catalog uses MySQL (`catalog-mysql`)
- carts uses DynamoDB Local (`carts-dynamodb`), table `Items`, endpoint `http://carts-dynamodb:8000`
- orders uses PostgreSQL (`orders-postgresql`) and RabbitMQ (`orders-rabbitmq`)
- checkout uses Redis (`checkout-redis`)

**LoadBalancer Service:** only `ui` (port 80).

## Checks
- `kubectl kustomize k8s/ | grep -c 'namespace: retail'` returns 33, one per namespaced object.
- No hardcoded reference to the `default` namespace in the rendered output (the only match is `RETAIL_UI_THEME: default`, a theme name).

## Deploy and open the store (S3-M02)
- Deploy: `kubectl apply -k k8s/`
- Wait: `kubectl wait --for=condition=available deployments --all -n retail --timeout=300s`
- Store URL (changes every session): `kubectl get svc ui -n retail -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'` then open it with `http://`. EXTERNAL-IP stays `<pending>` for 2-5 minutes while AWS creates the load balancer.

## Node capacity with the upstream defaults (store idle)
| Node | CPU | Memory |
|---|---|---|
| ip-10-0-1-147 (us-east-1a) | 115m (5%) | 1839Mi (55%) |
| ip-10-0-2-252 (us-east-1b) | 91m (4%) | 1525Mi (46%) |

- All 10 pods Running and Ready, 5 on each node, none Pending.
- `carts` and `catalog` restarted once at startup, then stayed stable.
- Headroom is about 45-54% memory per node. Measured without load: re-check when Prometheus and Grafana are added (S5).

## Smoke test (S3-M05)

- Run: `bash scripts/smoke_test.sh` (exit code 0 = PASS, 1 = FAIL).
- Checks: all pods in `retail` are Running and Ready; the home page and `/catalog` return 200 through the `ui` load balancer; the DynamoDB table `shopops-carts` is ACTIVE.
- Healthy cluster: `SMOKE TEST: PASS`.
- After `kubectl scale deploy ui -n retail --replicas=0`: `SMOKE TEST: FAIL`. Restore with `--replicas=1`.
- After restoring `ui`, the load balancer can take about a minute to serve again: the test may stay FAIL until then.
## Probes and resources (S3-M04)

| Service | Liveness probe | Readiness probe | CPU request | Memory request | CPU limit | Memory limit |
|---|---|---|---|---|---|---|
| carts | /actuator/health/liveness | /actuator/health/readiness | 256m | 512Mi | none | 512Mi |
| catalog | /health | /health | 256m | 256Mi | none | 256Mi |
| checkout | /health | /health | 128m | 256Mi | none | 256Mi |
| orders | /actuator/health/liveness | /actuator/health/readiness | 256m | 512Mi | none | 512Mi |
| ui | /actuator/health/liveness | /actuator/health/readiness | 200m | 512Mi | none | 512Mi |

- Checked on the cluster: the 5 application services have both probes; `carts-dynamodb` and `checkout-redis` (supporting services) have none.
- All pods kept RESTARTS stable, so no probe kills a pod by mistake.
- `kubectl top pods -n retail` (store idle): every pod uses 1-9m CPU, far below the requests.

## Horizontal Pod Autoscaler (S7-M01)

- Manifest: `k8s/hpa/ui-hpa.yaml` (`autoscaling/v2`), targeting `Deployment/ui` (`minReplicas: 2`, `maxReplicas: 5`, target CPU `50%` of the `200m` request).
- `k8s/kustomization.yaml` removes `/spec/replicas` from `Deployment/ui` so `kubectl apply -k k8s/` does not reset HPA-managed replica counts.
- Note for smoke test: restore `ui` with `--replicas=2` (matching `minReplicas`).
