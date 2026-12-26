#!/usr/bin/env python3
"""يتحقق من فهرس أصوات الأذان الحقيقي: الصيغة، والأعداد، والبصمات.

بيتنزّل أصغر ملف ويتأكد إن الحجم والبصمة مطابقين للفهرس.
    python3 tooling/verify_adhan_catalog.py
"""
import hashlib
import json
import re
import subprocess
import sys
import tempfile
import urllib.request

CATALOG = 'https://yusr-quran.pages.dev/audio/adhan/index.json'


def main() -> int:
    req = urllib.request.Request(CATALOG, headers={'User-Agent': 'yusr-check/1.0'})
    raw = urllib.request.urlopen(req, timeout=30).read().decode('utf-8')
    data = json.loads(raw)
    voices = data['voices']
    kinds = {}
    for v in voices:
        kinds[v.get('kind')] = kinds.get(v.get('kind'), 0) + 1

    bad = []
    for v in voices:
        if not re.fullmatch(r'[a-z0-9_\-]+', v.get('id', '')):
            bad.append(('id', v.get('id')))
        if not isinstance(v.get('bytes'), int) or v['bytes'] <= 0:
            bad.append(('bytes', v.get('id')))
        if not re.fullmatch(r'[0-9a-f]{64}', v.get('sha256', '')):
            bad.append(('sha256', v.get('id')))
        if not str(v.get('url', '')).startswith('https://'):
            bad.append(('url', v.get('id')))

    ids = [v['id'] for v in voices]
    print(f'count={len(voices)} kinds={kinds} unique_ids={len(set(ids)) == len(ids)}')
    print(f'total_bytes={sum(v["bytes"] for v in voices)} bad_entries={len(bad)}')
    if bad:
        print('bad:', bad[:10])
        return 1

    small = min(voices, key=lambda v: v['bytes'])
    with tempfile.NamedTemporaryFile(suffix='.mp3', delete=False) as fh:
        path = fh.name
    subprocess.run(['curl', '-sL', '--max-time', '120', '-o', path,
                    small['url']], check=True)
    blob = open(path, 'rb').read()
    ok = len(blob) == small['bytes'] and \
        hashlib.sha256(blob).hexdigest() == small['sha256']
    print(f'download {small["id"]} bytes={len(blob)} '
          f'expected={small["bytes"]} sha_match={ok}')
    return 0 if ok else 1


if __name__ == '__main__':
    sys.exit(main())
