"""The store's order service: products and orders in PostgreSQL, new orders to SQS."""

import json
import os

import boto3
import psycopg
from flask import Flask, jsonify, request

app = Flask(__name__)
region = os.environ["AWS_REGION"]

SCHEMA = """
CREATE TABLE IF NOT EXISTS products (
  id int PRIMARY KEY,
  name text NOT NULL,
  price_cents int NOT NULL
);
CREATE TABLE IF NOT EXISTS orders (
  id int GENERATED ALWAYS AS IDENTITY (START WITH 1001) PRIMARY KEY,
  product_id int NOT NULL REFERENCES products,
  quantity int NOT NULL,
  total_cents int NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
INSERT INTO products VALUES (1, 'Running shoes', 6000), (2, 'T-shirt', 2500), (3, 'Backpack', 4500)
ON CONFLICT (id) DO NOTHING;
"""
schema_ready = False


def connect():
    """Read the password from Secrets Manager each time, so rotation just works."""
    global schema_ready
    client = boto3.client("secretsmanager", region_name=region)
    secret = json.loads(
        client.get_secret_value(SecretId=os.environ["DB_SECRET_ARN"])["SecretString"]
    )
    db = psycopg.connect(
        host=os.environ["DB_HOST"],
        port=os.environ["DB_PORT"],
        dbname=os.environ["DB_NAME"],
        user=secret["username"],
        password=secret["password"],
        sslmode=os.environ.get("DB_SSLMODE", "require"),
        connect_timeout=5,
    )
    if not schema_ready:
        with db.transaction():
            # The lock stops two pods from creating the tables at the same moment.
            db.execute("SELECT pg_advisory_xact_lock(1)")
            db.execute(SCHEMA)
        schema_ready = True
    return db


def send_to_queue(order):
    boto3.client("sqs", region_name=region).send_message(
        QueueUrl=os.environ["ORDERS_QUEUE_URL"], MessageBody=json.dumps(order)
    )


@app.get("/api/healthz")
def healthz():
    return "ok"


@app.get("/api/products")
def products():
    with connect() as db:
        rows = db.execute("SELECT id, name, price_cents FROM products ORDER BY id").fetchall()
        total = db.execute("SELECT count(*) FROM orders").fetchone()[0]
    return jsonify(
        products=[{"id": r[0], "name": r[1], "price_cents": r[2]} for r in rows],
        orders=total,
    )


@app.post("/api/orders")
def create_order():
    body = request.get_json(silent=True)
    if not isinstance(body, dict):
        return jsonify(error="Send a JSON object"), 400
    product_id, quantity = body.get("product_id"), body.get("quantity", 1)
    if type(product_id) is not int or type(quantity) is not int or not 1 <= quantity <= 10:
        return jsonify(error="Send a product_id, and a quantity from 1 to 10"), 400

    with connect() as db:
        # The price comes from the database, never from the browser.
        row = db.execute(
            "INSERT INTO orders (product_id, quantity, total_cents) "
            "SELECT id, %(quantity)s, price_cents * %(quantity)s FROM products WHERE id = %(id)s "
            "RETURNING id, total_cents",
            {"id": product_id, "quantity": quantity},
        ).fetchone()
        if row is None:
            return jsonify(error="No such product"), 404
        name = db.execute("SELECT name FROM products WHERE id = %s", (product_id,)).fetchone()[0]
        order = {
            "order_id": row[0],
            "product": name,
            "quantity": quantity,
            "total_cents": row[1],
        }
        # If the queue refuses the order, the error also cancels the insert above.
        send_to_queue(order)
    return jsonify(order), 201
