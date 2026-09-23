#!/usr/bin/env python3
"""Static HTTP server with COOP/COEP/CORP headers for Web export testing."""

import argparse
import functools
import http.server
import os
import socketserver
import sys
import threading

DEFAULT_DIR = os.path.join(os.path.dirname(__file__), "repro", "build")


class WasmHTTPHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        super().end_headers()

    def do_GET(self):
        if self.path in ("/shutdown", "/_stop"):
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.end_headers()
            self.wfile.write(b"Server shutting down...\n")
            threading.Thread(target=self.server.shutdown, daemon=True).start()
            return
        super().do_GET()

    def log_message(self, *args):
        # Keep stdout clean and ASCII-only
        pass


WasmHTTPHandler.extensions_map = {
    **http.server.SimpleHTTPRequestHandler.extensions_map,
    ".wasm": "application/wasm",
    ".pck": "application/octet-stream",
    ".js": "text/javascript",
}


def run_server(directory: str, port: int) -> None:
    abs_dir = os.path.abspath(directory)
    if not os.path.exists(abs_dir):
        os.makedirs(abs_dir, exist_ok=True)

    socketserver.TCPServer.allow_reuse_address = True
    handler = functools.partial(WasmHTTPHandler, directory=abs_dir)
    with socketserver.TCPServer(("127.0.0.1", port), handler) as httpd:
        print(f"Serving {abs_dir} on http://127.0.0.1:{port}", flush=True)
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            pass
        finally:
            print("Server stopped.", flush=True)


def main() -> None:
    parser = argparse.ArgumentParser(description="Serve Godot Web export with cross-origin isolation")
    parser.add_argument("--dir", default=DEFAULT_DIR, help="Directory to serve")
    parser.add_argument("--port", type=int, default=8060, help="Port to bind (default 8060)")
    args = parser.parse_args()

    run_server(args.dir, args.port)


if __name__ == "__main__":
    main()
