"""Run the handler on the sample event with fake AWS clients: python3 lambda/test_local.py"""
import json
import os
import sys
from pathlib import Path
from unittest.mock import MagicMock

fake = MagicMock()
sys.modules["boto3"] = fake  # no AWS calls, no credentials needed
os.environ.update(TABLE_NAME="test-table", BUCKET_NAME="test-bucket")

import handler

event = json.loads((Path(__file__).parent / "events/sample_sns.json").read_text())
result = handler.lambda_handler(event, None)

put_item = fake.resource.return_value.Table.return_value.put_item
put_object = fake.client.return_value.put_object
assert put_item.call_count == 1 and put_object.call_count == 1
assert put_object.call_args.kwargs["Key"] == f"incidents/2026-12-10/{result['incident_ids'][0]}.json"
print("OK:", put_item.call_args.kwargs["Item"])
