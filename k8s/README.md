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
