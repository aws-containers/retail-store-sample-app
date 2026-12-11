# DynamoDB: cart persistence

## Table
- Name: shopops-carts
- Billing mode: PAY_PER_REQUEST (pay per use)
- Local test: DynamoDB Local container (amazon/dynamodb-local, port 8000)
- On AWS: created by Terraform (terraform/persistent/main.tf)

## Keys
- Hash key: id (String)
- Global secondary index: idx_global_customerId, hash key customerId (String), projection ALL

## Cart settings (environment variables)
| Variable | Local test | On AWS |
|---|---|---|
| RETAIL_CART_PERSISTENCE_PROVIDER | dynamodb | dynamodb |
| RETAIL_CART_PERSISTENCE_DYNAMODB_TABLE_NAME | shopops-carts | shopops-carts |
| RETAIL_CART_PERSISTENCE_DYNAMODB_ENDPOINT | http://ddb:8000 | not set (real DynamoDB) |
| RETAIL_CART_PERSISTENCE_DYNAMODB_CREATE_TABLE | true | not set (Terraform creates the table) |
| AWS_REGION | us-east-1 | us-east-1 |
| AWS keys | dummy local/local | none (the pod uses the node LabRole) |

## Local test results
The cart was reachable on port 8081 of the laptop.

| Operation | Request | Response |
|---|---|---|
| Add item | POST /carts/test1/items (add.json) | {"itemId":"abc","quantity":1,"unitPrice":10} |
| Read cart | GET /carts/test1 | {"customerId":"test1","items":[{"itemId":"abc","quantity":1,"unitPrice":10}]} |
| Update quantity | PATCH /carts/test1/items (update.json) | {"customerId":"test1","items":[{"itemId":"abc","quantity":3,"unitPrice":0}]} |
| Delete item | DELETE /carts/test1/items/abc | no body |
| Read cart again | GET /carts/test1 | {"customerId":"test1","items":[]} |

Result: add, read, update and delete all work.

Observation: after the PATCH the quantity became 3 but unitPrice became 0. The update request did not contain a price, so the cart stored the default. On AWS, include unitPrice in the update request if the price must be kept.

## Example item
{"itemId":"abc","quantity":1,"unitPrice":10}

## IAM actions the cart needs
GetItem, PutItem, UpdateItem, DeleteItem, Query, Scan, DescribeTable

## Notes
- On AWS, permissions come from the node LabRole, not from access keys.
- Do not set the ENDPOINT or CREATE_TABLE variables on AWS.
- Restart persistence test: add <result of docker restart cart, write OK if the item was still there>.