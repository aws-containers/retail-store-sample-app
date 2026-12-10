# Incident handler

CloudWatch alarm -> SNS `shopops-alerts` -> Lambda `shopops-incident-handler` -> DynamoDB + S3.

## Record schema (DynamoDB table `shopops-incidents`, all strings)

| Field | Meaning |
|---|---|
| id | uuid4, partition key |
| alarm_name | `AlarmName` from the notification |
| state | `NewStateValue` |
| reason | `NewStateReason` |
| time | `StateChangeTime` |
| source | `cloudwatch-alarm-via-sns` |

S3 object `incidents/<YYYY-MM-DD>/<id>.json`: the same fields plus `raw_alarm` (the full alarm message).

A retried delivery creates a new record with a new id.

## Environment variables

`TABLE_NAME`, `BUCKET_NAME`, and optionally `SKIP_DYNAMODB=true` (sandbox only).

## Local test

    python3 lambda/test_local.py
