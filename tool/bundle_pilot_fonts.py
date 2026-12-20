from pathlib import Path
import hashlib, json, re, sys
root = Path(sys.argv[1])
man = root / 'assets/FontManifest.json'
fonts = [{'asset': f'fonts/Roboto-{name}.ttf', 'weight': weight}
  for name, weight in [('Regular',400),('Medium',500),('Bold',700)]]
items = [entry for entry in json.loads(man.read_text()) if entry.get('family') != 'Roboto']
items.append({'family':'Roboto', 'fonts':fonts})
man.write_text(json.dumps(items, separators=(',', ':'))+'\n')
sw = root / 'flutter_service_worker.js'
body = sw.read_text()
m = re.search(r'const RESOURCES = (\{.*?\});', body, re.S)
assert m
resources = json.loads(m[1])
for path in [man, *[root/'assets'/a['asset'] for a in fonts], root/'assets/fonts/Roboto-LICENSE.txt', root/'index.html']:
    resources[path.relative_to(root).as_posix()] = hashlib.md5(path.read_bytes(), usedforsecurity=False).hexdigest()
if '/' in resources: resources['/'] = resources['index.html']
sw.write_text(body[:m.start(1)] + json.dumps(resources, indent=2) + body[m.end(1):])
bootstrap = root/'flutter_bootstrap.js'
new_version = int(hashlib.sha256(sw.read_bytes()).hexdigest()[:12], 16)
s, n = re.subn(r'(serviceWorkerVersion:\s*")[^"]+(")', rf'\g<1>{new_version}\2', bootstrap.read_text())
assert n == 1
bootstrap.write_text(s)
