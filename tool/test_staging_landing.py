#!/usr/bin/env python3
"""Smoke-test the actual built site through HTTP before deploying Hosting."""
import contextlib
import functools
import http.server
import sys
import threading
import urllib.request
from pathlib import Path
from urllib.parse import urljoin
from package_staging_landing import APP_LINK, PAGES, Page

def smoke(build):
    handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=str(build))
    with http.server.ThreadingHTTPServer(('127.0.0.1', 0), handler) as server:
        worker = threading.Thread(target=server.serve_forever, daemon=True)
        worker.start()
        origin = f'http://127.0.0.1:{server.server_port}'
        try:
            for page in PAGES:
                url = f'{origin}/welcome/{page}.html'
                with urllib.request.urlopen(url, timeout=5) as response:
                    parsed = Page()
                    parsed.feed(response.read().decode())
                    assert response.status == 200
                    assert len(parsed.entries) == (3 if page == 'index' else 2)
                for link in parsed.entries:
                    assert link == APP_LINK
                    with urllib.request.urlopen(urljoin(url, link), timeout=5) as response:
                        html = response.read().decode()
                        assert response.status == 200
                        assert 'flutter_bootstrap.js' in html
                        assert 'member-hub-section' not in html
            with urllib.request.urlopen(f'{origin}/flutter_bootstrap.js', timeout=5) as response:
                assert response.status == 200 and response.read()
            print('All seven pages lead to the actual Flutter entry; no duplicate login.')
        finally:
            server.shutdown()
            worker.join()

if __name__ == '__main__':
    smoke(Path(sys.argv[1]).resolve())
