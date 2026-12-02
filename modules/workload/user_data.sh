#!/usr/bin/env bash
set -Eeuo pipefail

mkdir -p /home/ec2-user/web
cat > /home/ec2-user/web/app.py <<'EOF'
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

chown -R ec2-user:ec2-user /home/ec2-user/web

cat > /etc/systemd/system/myapi.service <<'SVCEOF'
[Unit]
Description=Python ThreadingHTTPServer API
After=network.target

[Service]
Type=simple
User=ec2-user
WorkingDirectory=/home/ec2-user/web
ExecStart=/usr/bin/python3 -u /home/ec2-user/web/app.py
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
SVCEOF

systemctl daemon-reload
systemctl enable --now myapi.service
systemctl status myapi.service
