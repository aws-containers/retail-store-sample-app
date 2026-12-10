"""S6-M02: record CloudWatch alarm notifications in DynamoDB and S3."""
import json
import logging
import os
import uuid

import boto3

logger = logging.getLogger()
logger.setLevel(logging.INFO)

dynamodb = boto3.resource("dynamodb")
s3 = boto3.client("s3")


def lambda_handler(event, context):
    bucket = os.environ["BUCKET_NAME"]
    # Only for the Cloud Foundations Sandbox, which has no DynamoDB (docs/finops.md)
    skip_dynamodb = os.environ.get("SKIP_DYNAMODB", "false").lower() == "true"
    ids = []

    for record in event["Records"]:
        alarm = json.loads(record["Sns"]["Message"])
        incident = {
            "id": str(uuid.uuid4()),
            "alarm_name": alarm["AlarmName"],
            "state": alarm["NewStateValue"],
            "reason": alarm["NewStateReason"],
            "time": alarm["StateChangeTime"],
            "source": "cloudwatch-alarm-via-sns",
        }

        if not skip_dynamodb:
            dynamodb.Table(os.environ["TABLE_NAME"]).put_item(Item=incident)

        key = f"incidents/{incident['time'][:10]}/{incident['id']}.json"
        s3.put_object(
            Bucket=bucket,
            Key=key,
            Body=json.dumps({**incident, "raw_alarm": alarm}, indent=2),
            ContentType="application/json",
        )

        logger.info("Recorded incident %s (%s) at s3://%s/%s",
                    incident["id"], incident["alarm_name"], bucket, key)
        ids.append(incident["id"])

    return {"incident_ids": ids}
