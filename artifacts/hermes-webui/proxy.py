"""
Thin reverse proxy: strips /hermes prefix and forwards to the real hermes-webui server.
"""
import http.server
import urllib.request
import urllib.error
import os
import sys

PROXY_PORT = int(os.environ.get("PORT", "24206"))
BACKEND_PORT = 8787
PREFIX = "/hermes"


class ProxyHandler(http.server.BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        pass

    def _forward(self):
        path = self.path
        if path.startswith(PREFIX):
            path = path[len(PREFIX):]
        if not path or not path.startswith("/"):
            path = "/" + path

        backend_url = f"http://127.0.0.1:{BACKEND_PORT}{path}"

        headers = {}
        for key, val in self.headers.items():
            lower = key.lower()
            if lower in ("host", "connection", "transfer-encoding"):
                continue
            headers[key] = val

        body = None
        if self.command in ("POST", "PUT", "PATCH"):
            length = int(self.headers.get("Content-Length", 0))
            body = self.rfile.read(length) if length > 0 else b""

        req = urllib.request.Request(backend_url, data=body, headers=headers, method=self.command)
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                self.send_response(resp.status)
                for key, val in resp.headers.items():
                    if key.lower() in ("transfer-encoding", "connection"):
                        continue
                    self.send_header(key, val)
                self.end_headers()
                while True:
                    chunk = resp.read(65536)
                    if not chunk:
                        break
                    self.wfile.write(chunk)
        except urllib.error.HTTPError as e:
            self.send_response(e.code)
            for key, val in e.headers.items():
                if key.lower() in ("transfer-encoding", "connection"):
                    continue
                self.send_header(key, val)
            self.end_headers()
            self.wfile.write(e.read())
        except Exception as e:
            self.send_error(502, f"Bad Gateway: {e}")

    def do_GET(self): self._forward()
    def do_POST(self): self._forward()
    def do_PUT(self): self._forward()
    def do_PATCH(self): self._forward()
    def do_DELETE(self): self._forward()
    def do_HEAD(self): self._forward()
    def do_OPTIONS(self): self._forward()


if __name__ == "__main__":
    server = http.server.ThreadingHTTPServer(("0.0.0.0", PROXY_PORT), ProxyHandler)
    print(f"[proxy] Listening on 0.0.0.0:{PROXY_PORT} → localhost:{BACKEND_PORT}", flush=True)
    server.serve_forever()
