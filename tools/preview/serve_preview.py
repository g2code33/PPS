#!/usr/bin/env python3
"""Serve the single-file visual preview so it can be opened in a browser.

`preview_pps.html` uses no CDN and no build step, so any static file server would
do. This one exists for one reason: it answers `/` with the preview instead of a
directory listing, which is what a live-preview pane asks for.

    python3 tools/preview/serve_preview.py --port 8080

Then open http://localhost:8080/ (or the proxied preview URL).
"""

from __future__ import annotations

import argparse
import functools
import http.server
import socketserver
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
PREVIEW = "preview_pps.html"


class PreviewHandler(http.server.SimpleHTTPRequestHandler):
    """Static files from the repository root, with `/` redirected to the preview."""

    def do_GET(self) -> None:  # noqa: N802 — name fixed by the base class.
        if self.path in ("/", "/index.html"):
            self.send_response(302)
            self.send_header("Location", "/" + PREVIEW)
            self.end_headers()
            return
        super().do_GET()

    def end_headers(self) -> None:
        # The preview is a prototype that is edited constantly; a cached copy
        # would show the previous revision and read as a bug.
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def log_message(self, fmt: str, *args: object) -> None:
        print("preview: " + fmt % args)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=8080)
    parser.add_argument("--host", default="0.0.0.0")
    args = parser.parse_args()

    handler = functools.partial(PreviewHandler, directory=str(REPO_ROOT))
    socketserver.TCPServer.allow_reuse_address = True
    with socketserver.TCPServer((args.host, args.port), handler) as server:
        print(f"preview: http://{args.host}:{args.port}/ -> {PREVIEW}")
        server.serve_forever()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
