#!/usr/bin/env bash
set -euo pipefail
flutter pub get --enforce-lockfile
flutter test --no-pub --dart-define=CWN_DEMO=true test/demo_flow_test.dart
flutter build web --no-pub --release --dart-define=CWN_DEMO=true --base-href=/demo/ --no-web-resources-cdn
python3 - <<'PYTHON'
from pathlib import Path
p = Path('build/web/index.html')
s = p.read_text()
s = '\n'.join(line for line in s.splitlines() if 'download.agora.io' not in line)
s = s.replace('<head>', '<head>\n  <meta name="robots" content="noindex,nofollow">', 1)
s = s.replace('<title>Connect Well Nepal - Your Telehealth Partner</title>', '<title>ConnectWell Nepal | Early Access</title>')
p.write_text(s+'\n')
PYTHON

# Bundle the exact default typeface shipped with the pinned toolchain so the
# no-CDN build renders text on browsers that cannot reach the font CDN.
flutter_bin="$(dirname "$(realpath "$(command -v flutter)")")"
roboto="$flutter_bin/cache/dart-sdk/bin/resources/devtools/assets/fonts/Roboto"
install -m 644 "$roboto/Roboto-Regular.ttf" "$roboto/Roboto-Medium.ttf" \
  "$roboto/Roboto-Bold.ttf" tool/Roboto-LICENSE.txt build/web/assets/fonts/
python3 tool/bundle_pilot_fonts.py build/web
