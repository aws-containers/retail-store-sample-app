import json
import os
import uuid
from datetime import datetime, timezone

import boto3


def lambda_handler(event, context):
    records = event.get('Records')
    if not records:
        raise ValueError('No Records in event')
    table = boto3.resource('dynamodb').Table(os.environ['INCIDENTS_TABLE'])
    s3 = boto3.client('s3')
    saved = []
    for record in records:
        msg = json.loads(record['Sns']['Message'])
        for key in ('AlarmName', 'NewStateValue'):
            if key not in msg:
                raise ValueError('Missing field: ' + key)
        incident = {
            'id': str(uuid.uuid4()),
            'alarm': msg['AlarmName'],
            'state': msg['NewStateValue'],
            'reason': msg.get('NewStateReason', ''),
            'time': datetime.now(timezone.utc).isoformat(),
        }
        table.put_item(Item=incident)
        s3.put_object(
            Bucket=os.environ['REPORT_BUCKET'],
            Key='incidents/' + incident['id'] + '.json',
            Body=json.dumps(incident),
            ServerSideEncryption='AES256',
        )
        saved.append(incident['id'])
    return {'saved': saved}