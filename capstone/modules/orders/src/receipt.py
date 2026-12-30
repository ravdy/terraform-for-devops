"""Turns each order from the queue into a receipt in S3 and an email to the shop team."""

import json
import os

import boto3

s3 = boto3.client("s3")
sns = boto3.client("sns")


def write_receipt(order):
    order_id = int(order["order_id"])
    receipt = {
        "order_id": order_id,
        "product": order["product"],
        "quantity": order["quantity"],
        "total": f"${order['total_cents'] / 100:.2f}",
    }
    # SQS can deliver an order twice. The same order always gets the same file
    # name, so the second receipt replaces the first.
    s3.put_object(
        Bucket=os.environ["RECEIPTS_BUCKET"],
        Key=f"receipts/{order_id}.json",
        Body=json.dumps(receipt),
        ContentType="application/json",
    )
    sns.publish(
        TopicArn=os.environ["TOPIC_ARN"],
        Subject=f"Order {order_id} received",
        Message=f"{receipt['quantity']} x {receipt['product']}, total {receipt['total']}",
    )
    return order_id


def handler(event, context):
    failed = []
    for record in event["Records"]:
        try:
            order_id = write_receipt(json.loads(record["body"]))
            print(f"Receipt written for order {order_id}")
        except Exception as error:
            print(f"Message {record['messageId']} failed: {error!r}")
            failed.append({"itemIdentifier": record["messageId"]})
    # SQS keeps the messages listed here, and tries them again later.
    return {"batchItemFailures": failed}
