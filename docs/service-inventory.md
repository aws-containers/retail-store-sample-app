# ShopOps Service Inventory

| Service | Docker Image | Container Port | Health Endpoint | Depends On |
|---|---|---|---|---|
| UI | public.ecr.aws/aws-containers/retail-store-sample-ui:1.6.3 | 8080 | /actuator/health | cart, catalog, checkout, orders |
| Catalog | public.ecr.aws/aws-containers/retail-store-sample-catalog:1.6.3 | 8080 | /health | catalog-db, opensearch |
| Cart | public.ecr.aws/aws-containers/retail-store-sample-cart:1.6.3 | 8080 | /actuator/health | carts-db |
| Orders | public.ecr.aws/aws-containers/retail-store-sample-orders:1.6.3 | 8080 | /actuator/health | orders-db |
| Checkout | public.ecr.aws/aws-containers/retail-store-sample-checkout:1.6.3 | 8080 | /health | checkout-redis |