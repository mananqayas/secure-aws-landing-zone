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
cat > /opt/workload-service/app.py <<'EOF'
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse
import json

class MultiRequestHandler(BaseHTTPRequestHandler):
  def _send_json(self, status_code, payload):
    body = json.dumps(payload).encode("utf-8")
    self.send_response(status_code)
    self.send_header("Content-Type", "application/json; charset=utf-8")
    self.send_header("Content-Length", str(len(body)))
    self.end_headers()
    self.wfile.write(body)

  def do_GET(self):
    path = urlparse(self.path).path
    if path == "/":
      self._send_json(200, {"message": "Home endpoint"})
    if path == "/health":
      self._send_json(200, {"status": "healthy"})
    else:
      self._send_json(404, {"error": "Not Found"})


server = ThreadingHTTPServer(("0.0.0.0", 8080), MultiRequestHandler)
print("Server listening on port 8080")

server.serve_forever()
EOF

sudo chown root:workload-user /opt/workload-service/app.py
sudo chmod 0750 /opt/workload-service/app.py
sudo chown root:root /opt/workload-service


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
