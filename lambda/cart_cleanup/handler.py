import os
import time
import json
import boto3
from boto3.dynamodb.conditions import Attr

dynamodb = boto3.resource("dynamodb")
TABLE_NAME = os.environ.get("CARTS_TABLE_NAME", "shopops-carts")
TTL_SECONDS = int(os.environ.get("CART_TTL_SECONDS", "86400"))


def lambda_handler(event, context):
    table = dynamodb.Table(TABLE_NAME)
    cutoff = int(time.time()) - TTL_SECONDS
    deleted = 0

    try:
        response = table.scan(
            FilterExpression=Attr("updatedAt").lt(cutoff)
        )
        items = response.get("Items", [])
        with table.batch_writer() as batch:
            for item in items:
                if "id" in item:
                    batch.delete_item(Key={"id": item["id"]})
                    deleted += 1
    except Exception as exc:
        print(f"Scan/cleanup skipped or table not ready: {exc}")
        return {
            "statusCode": 200,
            "body": json.dumps({"table": TABLE_NAME, "deleted": 0, "note": str(exc)}),
        }

    print(f"Cleaned {deleted} expired carts from {TABLE_NAME}")
    return {
        "statusCode": 200,
        "body": json.dumps({"table": TABLE_NAME, "deleted": deleted}),
    }
