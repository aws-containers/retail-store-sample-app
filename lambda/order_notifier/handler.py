import json
import os
from datetime import datetime, timezone


def lambda_handler(event, context):
    body = event.get("body", event)
    if isinstance(body, str):
        try:
            body = json.loads(body)
        except json.JSONDecodeError:
            body = {"raw": body}

    order_id = body.get("orderId", "ORD-TEST-001")
    customer_id = body.get("customerId", "guest")
    total = body.get("total", 0.0)

    record = {
        "event": "ORDER_CONFIRMED",
        "environment": os.environ.get("ENVIRONMENT", "learner-lab"),
        "orderId": order_id,
        "customerId": customer_id,
        "total": total,
        "timestamp": datetime.now(timezone.utc).isoformat(),
    }
    print(json.dumps(record))

    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps({"message": "Order notification processed", "order": record}),
    }
