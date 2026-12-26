#!/usr/bin/env python3
"""Package the reviewed landing pages beside the real Flutter staging entry."""
import argparse
import shutil
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urlsplit

PAGES = ('index', 'care', 'resources', 'partnerships', 'sathi', 'emergency', 'contact')
FILES = tuple(f'{page}.html' for page in PAGES) + (
    'home.css', 'home.js', 'site-i18n.js', 'google-sans.woff2',
    'GoogleSans-OFL.txt', 'favicon.png', 'connectwell-mark.webp',
    'connectwell-logo.webp', 'care-walkthrough-v2.mp4',
    'care-walkthrough-v2.webp', 'assets/telehealth.jpg',
    'assets/partnerships.jpg', 'assets/wellbeing.jpg',
)
APP_LINK = '/?from=welcome'

class Page(HTMLParser):
    def __init__(self):
        super().__init__()
        self.entries = []
        self.references = []
        self.noindex = False
        self.has_auth_script = False

    def handle_starttag(self, tag, attr):
        attrs = dict(attr)
        if tag == 'a' and 'data-app-entry' in attrs:
            self.entries.append(attrs.get('href'))
        if tag == 'meta' and attrs.get('name') == 'robots':
            self.noindex = 'noindex' in attrs.get('content', '')
        if tag == 'script' and ('login.js' in attrs.get('src', '') or 'firebase' in attrs.get('src', '')):
            self.has_auth_script = True
        for name in ('src', 'href', 'poster'):
            if name in attrs and attrs[name]:
                self.references.append(attrs[name])

def package(source: Path, build: Path):
    entry = build / 'index.html'
    if not entry.is_file() or 'flutter_bootstrap.js' not in entry.read_text():
        raise ValueError('The destination is not a built Flutter web app.')
    if not (build / 'flutter_bootstrap.js').is_file():
        raise ValueError('Flutter bootstrap is missing.')
    dest = build / 'welcome'
    if dest.exists():
        raise ValueError('Landing output already exists: refusing to overwrite.')
    for name in FILES:
        src = source / name
        dst = dest / name
        dst.parent.mkdir(parents=True, exist_ok=True)
        if not src.is_file() or src.is_symlink():
            raise ValueError(f'Invalid reviewed landing asset: {name}')
        shutil.copyfile(src, dst)
    for page in PAGES:
        path = dest / f'{page}.html'
        content = path.read_text()
        parsed = Page()
        parsed.feed(content)
        if (len(parsed.entries) != (3 if page == 'index' else 2)
                or set(parsed.entries) != {APP_LINK}
                or parsed.has_auth_script or not parsed.noindex):
            raise ValueError(f'Invalid account entry on {path.name}')
        for ref in parsed.references:
            u = urlsplit(ref)
            if u.scheme or u.netloc or not u.path:
                continue
            if ref == APP_LINK:
                continue
            target = (dest / u.path).resolve()
            if not target.is_relative_to(dest.resolve()) or not target.is_file():
                raise ValueError(f'Invalid local link on {path.name}: {ref}')
    if (dest / 'login.html').exists() or (dest / 'firebase-web-config.json').exists():
        raise ValueError('Standalone authentication is not permitted.')
    return dest

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('source', type=Path)
    parser.add_argument('build', type=Path)
    args = parser.parse_args()
    print(f'Integrated landing: {package(args.source, args.build)}')
