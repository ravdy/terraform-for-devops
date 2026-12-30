"""A tiny API that counts visits in PostgreSQL."""

import json
import os

import boto3
import psycopg
from flask import Flask, jsonify

app = Flask(__name__)


def connect():
    """Read the password from Secrets Manager each time, so rotation just works."""
    client = boto3.client("secretsmanager", region_name=os.environ["AWS_REGION"])
    secret = json.loads(
        client.get_secret_value(SecretId=os.environ["DB_SECRET_ARN"])["SecretString"]
    )
    return psycopg.connect(
        host=os.environ["DB_HOST"],
        port=os.environ["DB_PORT"],
        dbname=os.environ["DB_NAME"],
        user=secret["username"],
        password=secret["password"],
        sslmode=os.environ.get("DB_SSLMODE", "require"),
        connect_timeout=5,
    )


@app.get("/api/healthz")
def healthz():
    return "ok"


@app.post("/api/visits")
def visits():
    with connect() as db:
        # The lock stops two pods from creating the table at the same moment.
        db.execute("SELECT pg_advisory_xact_lock(1)")
        db.execute("CREATE TABLE IF NOT EXISTS visits (id int PRIMARY KEY, total bigint NOT NULL)")
        total = db.execute(
            "INSERT INTO visits VALUES (1, 1) "
            "ON CONFLICT (id) DO UPDATE SET total = visits.total + 1 RETURNING total"
        ).fetchone()[0]
    return jsonify(visits=total)
