"""Serve the frontend independently and proxy its requests to the local API."""

import argparse
import http.client
import json
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

ROUTES = {
    "/health": "GET",
    "/api/v1/planner/places": "GET",
    "/api/v1/planner/airports": "GET",
    "/api/v1/planner/routes": "POST",
    "/api/v1/places/suggestions": "GET",
    "/api/v1/airports": "GET",
    "/api/v1/flights/search": "POST",
}
PUBLIC = Path(__file__).resolve().parent / "public"


class ConsoleHandler(SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def do_GET(self):
        path = urlsplit(self.path).path
        if path.startswith("/api/") or path == "/health":
            self.proxy()
        else:
            super().do_GET()

    def do_POST(self):
        self.proxy()

    def list_directory(self, path):
        self.send_error(404)

    def proxy(self):
        path = urlsplit(self.path).path
        if ROUTES.get(path) != self.command:
            self.send_error(405)
            return
        payload = None
        if self.command == "POST":
            if self.headers.get_content_type() != "application/json":
                self.send_error(415)
                return
            try:
                length = int(self.headers.get("Content-Length", 0))
            except ValueError:
                self.send_error(400)
                return
            if not 0 < length <= 65536:
                self.send_error(413)
                return
            payload = self.rfile.read(length)
        conn = http.client.HTTPConnection(
            "127.0.0.1", self.server.backend_port, timeout=420 if path == "/api/v1/planner/routes" else 75
        )
        try:
            conn.request(self.command, self.path, body=payload, headers={"Content-Type": "application/json"})
            response = conn.getresponse()
            data = response.read()
            status = response.status
        except (OSError, http.client.HTTPException):
            status = 502
            data = json.dumps(
                {"detail": "Local backend unavailable. Start FastAPI and check the backend port."}
            ).encode()
        finally:
            conn.close()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        try:
            self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError):
            pass


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=4173)
    parser.add_argument("--backend-port", type=int, default=8000)
    args = parser.parse_args()
    with ThreadingHTTPServer(("127.0.0.1", args.port), partial(ConsoleHandler, directory=str(PUBLIC))) as server:
        server.backend_port = args.backend_port
        print(f"HopFlight: http://127.0.0.1:{args.port}", flush=True)
        server.serve_forever()
