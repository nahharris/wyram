"""Serve a built bundle the way the blog does: under /wyram/, next to other pages."""

import http.server
import os
import sys
import threading
from pathlib import Path

GAME = "/wyram/"

# Windows takes these from the registry, where .js is often text/plain.
TYPES = {
    ".css": "text/css",
    ".html": "text/html",
    ".js": "text/javascript",
    ".json": "application/json",
    ".mjs": "text/javascript",
    ".svg": "image/svg+xml",
    ".ttf": "font/ttf",
    ".txt": "text/plain",
    ".wasm": "application/wasm",
}

# Stands for an article of the blog. It links to the game and loads none of it.
ARTICLE = b'<!doctype html><title>An article</title><a href="/wyram/">Play Wyram</a>'


class Host:
    """A static server with no headers of its own, like GitHub Pages."""

    def __init__(self, directory):
        self.directory = Path(directory).resolve()
        self.requests = []  # (method, path) in order of arrival
        self.refused = []  # what was asked for after the network was cut
        self.sent = 0  # bytes of files served, before any compression a real host adds
        self.offline = False
        host = self

        class Handler(http.server.SimpleHTTPRequestHandler):
            extensions_map = {**http.server.SimpleHTTPRequestHandler.extensions_map, **TYPES}

            def log_message(self, *_):
                pass

            def translate_path(self, path):
                inside = path.split("?", 1)[0].split("#", 1)[0][len(GAME):]
                return super().translate_path("/" + inside)

            def copyfile(self, source, output):
                host.sent += os.fstat(source.fileno()).st_size
                super().copyfile(source, output)

            def answer(self):
                path = self.path.split("?", 1)[0]
                if host.offline:
                    host.refused.append((self.command, path))
                    self.close_connection = True
                    self.connection.close()
                    return
                host.requests.append((self.command, path))
                if self.command not in ("GET", "HEAD"):
                    self.send_error(405)
                elif path == "/":
                    self.send_response(200)
                    self.send_header("Content-Type", "text/html")
                    self.send_header("Content-Length", str(len(ARTICLE)))
                    self.end_headers()
                    if self.command == "GET":
                        self.wfile.write(ARTICLE)
                elif not path.startswith(GAME):
                    self.send_error(404)
                elif self.command == "GET":
                    super().do_GET()
                else:
                    super().do_HEAD()

            do_GET = do_HEAD = do_POST = do_PUT = do_PATCH = do_DELETE = answer

        class Server(http.server.ThreadingHTTPServer):
            def handle_error(self, request, client_address):
                # A browser that closes or reloads drops its downloads.
                if not isinstance(sys.exc_info()[1], ConnectionError):
                    super().handle_error(request, client_address)

        self.server = Server(
            ("127.0.0.1", 0), lambda *request: Handler(*request, directory=str(self.directory))
        )
        self.server.daemon_threads = True
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.outside = f"http://127.0.0.1:{self.server.server_port}/"
        self.url = self.outside + GAME.lstrip("/")

    def cut(self):
        """Refuse every later request without an answer."""
        self.offline = True

    def close(self):
        self.server.shutdown()
        self.server.server_close()
