#!/usr/bin/env bash
set -Eeuo pipefail

sudo useradd \
  --system \
  --user-group \
  --no-create-home \
  --shell /sbin/nologin \
  workload-user

sudo mkdir -p /opt/workload-service
sudo dnf install -y python3-psycopg2
cat > /opt/workload-service/db_manager.py <<'EOF'
import os
import logging
import threading
import time
from contextlib import contextmanager

import psycopg2
from psycopg2 import pool, extensions

from aws_secrets import get_rds_credentials

logger = logging.getLogger("payment_service.db")

class DBManager:
  def __init__(self):
    self.lock = threading.Lock()
    self.refresh_lock = threading.Lock()
    
    # Create the initial pool during applications startup.
    self.current = self._new_pool()

    # Number of requests using a reserving pool.
    self.active = {self.current: 0}

    # Pools that must no longer serve new requests
    self.retired = set()
    logger.info("DB_MANAGER_READY pool=%s", hex(id(self.current)))
  
  def _new_pool(self):
    logger.info("SECRET_FETCH_START")

    user, password = get_rds_credentials(
        os.environ["SecretARN"],
        os.environ["AWS_REGION"]
    )

    logger.info("SECRET_FETCH_SUCCESS")
    logger.info("POOL_CREATE_START")

    new_pool = pool.ThreadedConnectionPool(
        minconn=1,
        maxconn=5,
        host=os.environ["DB_HOST"],
        dbname=os.environ["DB_NAME"],
        user=user,
        password=password,
        sslmode="require",
        connect_timeout=5,
        application_name="myapi-service"
        )

    logger.info("POOL_CREATED: pool=%s minconn=1 maxconn=5", hex(id(new_pool)))

    return new_pool
    
  def _release(self, selected):
    close_pool = False

    with self.lock:
      self.active[selected] -= 1
      remaining = self.active[selected]

      if (selected in self.retired and remaining == 0):
        self.retired.remove(selected)
        del self.active[selected]
        close_pool = True

    logger.warning("POOL_RELEASE pool=%s remaining=%d", hex(id(selected)), remaining)

    if close_pool:
      logger.warning("RETIRED_POOL_CLOSING pool=%s", hex(id(selected)))

      selected.closeall()

      logger.warning("RETIRED_POOL_CLOSED pool=%s", hex(id(selected)))

  def refresh(self, failed_pool):
    logger.warning("REFRESH_REQUESTED pool=%s", hex(id(failed_pool)))
    
    # Prevent multiple threads from refreshing at once.
    with self.refresh_lock:

      with self.lock:
        if failed_pool is not self.current:
          logger.info(
              "REFRESH_SKIPPED already_replaced"
            )
          return

      new_pool = None

      # Retry during a possible rotation transition
      for attempt in range(3):
        try:
          logger.info("REFRESH_ATTEMPT number=%d", attempt + 1)

          new_pool = self._new_pool()
          break

        except psycopg2.OperationalError:
          logger.warning("REFRESH_CONNECT_FAILED attempt=%d", attempt + 1)

          if attempt == 2:
            raise

          time.sleep(attempt + 1)
      # Atomically switch which pool new requests use
      with self.lock:
        old_pool = self.current
        self.current = new_pool

        self.active[new_pool] = 0
        self.retired.add(old_pool)

        close_old = self.active[old_pool] == 0

        if close_old:
          self.retired.remove(old_pool)
          del self.active[old_pool]

      logger.warning("POOL_SWITCH old=%s new=%s", hex(id(old_pool)), hex(id(new_pool)))

      if close_old:
        logger.warning("RETIRED_POOL_CLOSING pool=%s", hext(id(old_pool)))

        old_pool.closeall()

        logger.warning("RETIRED_POOL_CLOSED pool=%s", hex(id(old_pool)))
  @staticmethod
  def _is_auth_failure(exc):
    # SQLSTATE 28P01 = invalid_password
    if exc.pgcode == "28P01":
      return True
    
    # Some connection-establishment failures have
    # no SQLState exposed by psycopg2/libpq.
    return (
        exc.pgcode is None
        and "password authentication failed"
        in str(exc).lower()
      )
  @contextmanager
  def connection(self):
    # Retry only connection acquisition/validation
    # Never automatically replay the caller's SQL
    for attempt in range(3):
      
      with self.lock:
        selected = self.current
        self.active[selected] += 1

      conn = None

      logger.info("POOL_SELECTED pool=%s attempt=%d", hex(id(selected)), attempt + 1)

      try:
        logger.info(
              "BORROW_START pool=%s",
              hex(id(selected))
          )
        conn = selected.getconn()
        
        # A borrowed connection might have become
        # unusable while sitting idle in the pool.
        if conn.closed:
          raise psycopg2.OperationalError("Borrowed PostgreSQL connection is closed")


        # Verify that the session is usable
        with conn.cursor() as cur:
          cur.execute("SELECT 1")

        # End the health-check transition
        conn.rollback()

        logger.info(
            "BORROW_SUCCESS pool=%s, backend_pid=%s",
            hex(id(selected)),
            conn.get_backend_pid()
          )
  
      except psycopg2.OperationalError as exc:
        logger.warning(
              "CONNECTION_FAILED pool=%s sqlstate=%s",
              hex(id(selected)), exc.pgcode
          )

        try:
          if conn is not None:
            selected.putconn(conn, close=True)
        finally:
            selected._release(selected)
        if self._is_auth_failure(exc):
          logger.warning("AUTH_FAILURE_REFRESH_TRIGGERED")
          self.refresh(selected)

        elif attempt == 2:
          raise

        else:
          logger.warning("BROKEN_CONNECTION_RETRY")
  
        continue

      except Exception:
        try:
          if conn is not None:
            selected.putconn(conn, close=True)
        finally:
          self._release(selected)
        raise
    # The connection is healthy and ready for app.py
    try:
      yield conn
    finally:
      try:
        # Discard a connection left in a failed
        # transaction or a broken connection
        discard = (
                  conn.close != 0
                  or conn.get_transaction_status()
                  != psycopg2.extensions.TRANSACTION_STATUS_IDLE
                )

        selected.putconn(conn, close=discard)

        logger.info(
            "CONNECTION_RETURNED pool=%s discarded=%s",
            hex(id(selected)), discard
          )
      finally:
         self._release(selected)
      return
    raise psycopg2.OperationalError(
      "Database connection unavailable after retries"
          )
      
db_manager = DBManager()
EOF
sudo chown root:workload-user /opt/workload-service/db_manager.py
sudo chmod +x /opt/workload-service/db_manager.py
sudo chmod 0750 /opt/workload-service/db_manager.py
cat > /opt/workload-service/aws_secrets.py <<'EOF'
import datetime
import hashlib
import hmac
import json
import urllib.request




IMDS_BASE="http://169.254.169.254/latest"


def get_imds_credentials():
  # 1. Get IMDV2 session token
  token_req = urllib.request.Request(
      f"{IMDS_BASE}/api/token",
      method="PUT",
      headers={
          "X-aws-ec2-metadata-token-ttl-seconds": "21600"
          },
    )
  with urllib.request.urlopen(token_req, timeout=2) as resp:
    imds_token = resp.read().decode("utf-8")

  headers = {"X-aws-ec2-metadata-token": imds_token}

  # 2. Get Attached IAM Role name
  role_req = urllib.request.Request(
      f"{IMDS_BASE}/meta-data/iam/security-credentials/",
      headers=headers
    )
  with urllib.request.urlopen(role_req, timeout=2) as resp:
    role_name = resp.read().decode("utf-8").strip()

  # 3. Fetch temporary AWS credentials
  creds_req = urllib.request.Request(
    f"{IMDS_BASE}/meta-data/iam/security-credentials/{role_name}",
    headers=headers
    )
  with urllib.request.urlopen(creds_req, timeout=2) as resp:
    return json.loads(resp.read().decode("utf-8"))

def _sign(key, msg):
  return hmac.new(key, msg.encode("utf-8"), hashlib.sha256).digest()

def _get_signature_key(secret_key, date_stamp, region, service):
  k_date = _sign(("AWS4" + secret_key).encode("utf-8"), date_stamp)
  k_region = _sign(k_date, region)
  k_service = _sign(k_region, service)
  return _sign(k_service, "aws4_request")
  
def get_rds_credentials(secret_arn, region):
  creds = get_imds_credentials()
  access_key = creds["AccessKeyId"]
  secret_key = creds["SecretAccessKey"]
  session_token = creds["Token"]

  service = "secretsmanager"
  host = f"secretsmanager.{region}.amazonaws.com"
  endpoint = f"https://{host}/"
  target = "secretsmanager.GetSecretValue"
  payload = json.dumps({"SecretId": secret_arn})


  now = datetime.datetime.now(datetime.timezone.utc)
  amz_date = now.strftime("%Y%m%dT%H%M%SZ")
  date_stamp = now.strftime("%Y%m%d")

  # Canonical request
  payload_hash = hashlib.sha256(payload.encode("utf-8")).hexdigest()
  canonical_headers = (
        f"content-type:application/x-amz-json-1.1\n"
        f"host:{host}\n"
        f"x-amz-date:{amz_date}\n"
        f"x-amz-security-token:{session_token}\n"
        f"x-amz-target:{target}\n"
      )
  signed_headers = "content-type;host;x-amz-date;x-amz-security-token;x-amz-target"
  canonical_request = (f"POST\n/\n\n{canonical_headers}\n{signed_headers}\n{payload_hash}")

  algorithm = "AWS4-HMAC-SHA256"
  credential_scope = f"{date_stamp}/{region}/{service}/aws4_request"
  req_hash = hashlib.sha256(canonical_request.encode("utf-8")).hexdigest()
  string_to_sign = f"{algorithm}\n{amz_date}\n{credential_scope}\n{req_hash}"

  signing_key = _get_signature_key(secret_key, date_stamp, region, service)
  signature = hmac.new(
      signing_key, string_to_sign.encode("utf-8"), hashlib.sha256).hexdigest()

  auth_header = (
        f"{algorithm} Credential={access_key}/{credential_scope}, "
        f"SignedHeaders={signed_headers}, Signature={signature}"
      )
  req = urllib.request.Request(
        endpoint,
        data=payload.encode("utf-8"),
        method="POST",
        headers={
          "Content-Type": "application/x-amz-json-1.1",
          "X-Amz-Date": amz_date,
          "X-Amz-Security-Token": session_token,
          "X-Amz-Target": target,
          "Authorization": auth_header,
          
          },
         
      )
  with urllib.request.urlopen(req, timeout=2) as resp:
    data = json.loads(resp.read().decode("utf-8"))
    secret = json.loads(data["SecretString"])
    return secret["username"], secret["password"]
EOF
cat > /opt/workload-service/app.py <<'EOF'
import json
import os
from decimal import Decimal, InvalidOperation
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from psycopg2 import pool
from psycopg2.extras import RealDictCursor
from urllib.parse import urlparse
import threading
from aws_secrets import get_rds_credentials
import logging
import sys

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s [%(threadName)s %(name)s: %(message)s]",
    stream=sys.stdout,
    force=True
  )
from db_manager import db_manager


# 1. Fetch credentials from Secrets Manager into memory on startup
#
db_user, db_pass = get_rds_credentials(
  secret_arn=os.environ["SecretARN"],
  region=os.environ["AWS_REGION"]
)

# 2. Initialize thread-safe connection pool
db_pool = pool.ThreadedConnectionPool(
  minconn=1,
  maxconn=5,
  host=os.environ["DB_HOST"],
  dbname=os.environ["DB_NAME"],
  user=db_user,
  password=db_pass,
  sslmode="require"
)

db_semaphore = threading.BoundedSemaphore(5)

def init_db():
  with db_manager.connection() as conn:
    try:
      with conn.cursor() as cur:
        """Create the orders table on startup if it does not already exist."""
        create_table_sql = """
          CREATE TABLE IF NOT EXISTS orders (
            id SERIAL PRIMARY KEY,
            customer_name VARCHAR(255) NOT NULL,
            item VARCHAR(255) NOT NULL,
            quantity INTEGER NOT NULL CHECK (quantity > 0),
            price NUMERIC(10,2) NOT NULL CHECK (price >= 0),
            created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
          );
        """
      conn.commit()
      print("Database initialized: 'orders' table is ready.")
    except Exception:
      conn.rollback()
      raise


def json_serializer(obj):
  """Serialize Decimal and datetime objects returned by PostgreSQL."""
  if isinstance(obj, Decimal):
    return float(obj)
  if hasattr(obj, "isoformat"):
    return obj.isoformat()
  raise TypeError(f"Type {type(obj)} not serializable")

def validate_order_payload(data):
  """Validate incoming POST /orders JSON payload. Returns (cleaned_data, error_msg)."""
  if not isinstance(data, dict):
    return None, "Request body must be a JSON object"
  required_fields = ["customer_name", "item", "quantity", "price"]
  missing = [f for f in required_fields if f not in data or data[f] is None]
  if missing:
    return None, f"Missing required fields: {', '.join(missing)}"
  customer_name = str(data["customer_name"]).strip()
  item = str(data["item"]).strip()
  if not customer_name or not item:
    return None, "'customer_name' and 'item' must be non-empty strings."
  # validate quantity (must be a positive integer, rejecting booleans)
  quantity = data["quantity"]
  if isinstance(quantity, bool) or not isinstance(quantity, int) or quantity <=0:
    return None, "'quantity' must be a positive integer"
  # Validate price (must be a non-negative number)
  if isinstance(data["price"], bool):
    return None, "'price' must be a valid non-negative number."
  try:
    price = Decimal(str(data["price"]))
    if price < 0 or not price.is_finite():
      return None, "'price' must be non-negative number."
  except (InvalidOperation, ValueError):
    return None, "'price' must be a valid non-negative number."
  return {
      "customer_name": customer_name,
      "item": item,
      "quantity": quantity,
      "price": price
    }, None

class MultiRequestHandler(BaseHTTPRequestHandler):
  def _send_json(self, status_code, payload):
    body = json.dumps(payload, default=json_serializer).encode("utf-8")
    self.send_response(status_code)
    self.send_header("Content-Type", "application/json; charset=utf-8")
    self.send_header("Content-Length", str(len(body)))
    self.end_headers()
    self.wfile.write(body)

  def do_GET(self):
    path = urlparse(self.path).path
    if path == "/":
      self._send_json(200, {"message": "Home endpoint"})

    elif path == "/health":
      self._send_json(200, {"status": "healthy"})

    elif path == "/orders":
      try:
        with db_semaphore:
          with db_manager.connection() as conn:
            with conn.cursor(cursor_factory=RealDictCursor) as cur:
              cur.execute("""
                  SELECT id, customer_name, item, quantity, price, created_at
                  FROM orders
                  ORDER BY id DESC;
                """)
              orders = cur.fetchall()
            conn.rollback() # End read-only transaction
        self._send_json(200, orders)
      except Exception:
        self._send_json(
              503, {"error": "Database temporarily unavailable"}
          )
    
        
    else:
      self._send_json(404, {"error": "Not Found"})

  def do_POST(self):
    path = urlparse(self.path).path
    if path != "/orders":
      self._send_json(404, {"error": "Not found"})
      return
    
    # Read and parse JSON body
    content_length = int(self.headers.get("Content-Length", 0))
    if content_length == 0:
      self._send_json(400, {"error": "Empty request body"})
      return
    try:
      raw_body = self.rfile.read(content_length).decode("utf-8")
      payload = json.loads(raw_body)
    except (UnicodeDecodeError, json.JSONDecodeError):
      self._send_json(400, {"error": "Invalid JSON payload"})
      return
    
    cleaned, err = validate_order_payload(payload)
    if err:
      self._send_json(400, {"error": err})
      return
    # Insert into PostgreSQL using parameterized query
    with db_semaphore:
      try:
        with db_manager.connection() as conn:
          try:
            with conn.cursor() as cur:
              cur.execute(
                """
                INSERT INTO orders (customer_name, item, quantity, price)
                VALUES (%s, %s, %s, %s)
                RETURNING id, customer_name, item, quantity, price, created_at;
                """,
                (
                    cleaned["customer_name"],
                    cleaned["item"],
                    cleaned["quantity"],
                    cleaned["price"],
                ),
              )
              new_order = cur.fetchone()
            conn.commit()
          except Exception:
            conn.rollback()
            raise
        self._send_json(201, new_order)
      except Exception:
        self._send_json(
          503, {"error": "Database operation failed"}
          )
    
if __name__ == "__main__":
  init_db()
  server = ThreadingHTTPServer(("0.0.0.0", 8080), MultiRequestHandler)
  print("Server listening on port 8080...")
  server.serve_forever()
EOF

sudo chown root:workload-user /opt/workload-service/app.py
sudo chmod 0750 /opt/workload-service/app.py
sudo chown root:root /opt/workload-service
sudo chown root:workload-user /opt/workload-service/aws_secrets.py
sudo chmod 0750 /opt/workload-service/aws_secrets.py


cat > /etc/systemd/system/myapi.service <<'SVCEOF'
[Unit]
Description=Python ThreadingHTTPServer API
After=network-online.target
Wants=network-online.target

[Service]
Type=simple

User=workload-user
Group=workload-user

WorkingDirectory=/opt/workload-service
ExecStart=/usr/bin/python3 -u /opt/workload-service/app.py

Environment="SecretARN=${key_arn}"
Environment="DB_HOST=${db_host}"
Environment="DB_NAME=${db_name}"
Environment="AWS_REGION=ca-central-1"

Restart=always
RestartSec=3

NoNewPrivileges=true
PrivateTmp=true

[Install]
WantedBy=multi-user.target
SVCEOF

systemctl daemon-reload
systemctl enable --now myapi.service
systemctl status myapi.service
