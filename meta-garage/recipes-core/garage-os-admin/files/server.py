#!/usr/bin/env python3

import json
import mimetypes
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

from api import firmware

BASE_DIR = Path(__file__).resolve().parent
STATIC_DIR = BASE_DIR / "static"

HOST = "0.0.0.0"
PORT = 8080


class AdminHandler(BaseHTTPRequestHandler):

    def send_json(self, status, data):
        body = json.dumps(data).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def serve_static(self, filename):
        path = (STATIC_DIR / filename).resolve()

        if not path.is_relative_to(STATIC_DIR.resolve()) or not path.is_file():
            self.send_error(404)
            return

        content = path.read_bytes()
        content_type = mimetypes.guess_type(str(path))[0]
        self.send_response(200)
        self.send_header(
            "Content-Type", content_type or "application/octet-stream"
        )
        self.send_header("Content-Length", str(len(content)))
        self.end_headers()
        self.wfile.write(content)

    def do_GET(self):
        path = urlparse(self.path).path

        if path == "/":
            return self.serve_static("index.html")

        if path in ("/app.js", "/style.css"):
            return self.serve_static(path[1:])

        if path == "/api/status":
            return self.send_json(200, firmware.get_status())

        if path == "/api/firmware/status":
            return self.send_json(200, firmware.get_upgrade_status())

        self.send_error(404)

    def do_POST(self):
        path = urlparse(self.path).path

        if path == "/api/firmware/upload":
            return self.send_json(
                *firmware.upload(self)
            )

        if path == "/api/firmware/upgrade":
            return self.send_json(
                *firmware.start_upgrade()
            )

        self.send_error(404)

    def log_message(self, fmt, *args):
        print("[garage-os-admin] " + fmt % args, flush=True)


def main():
    server = ThreadingHTTPServer((HOST, PORT), AdminHandler)
    print(
        f"[garage-os-admin] Listening on http://{HOST}:{PORT}",
        flush=True
    )

    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()