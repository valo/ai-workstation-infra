#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

for f in scripts/*.sh; do
  bash -n "$f"
done

python3 - <<'PY'
from pathlib import Path
import re, sys
root = Path('.')
# Public repo guardrails: plaintext runtime secrets must stay out of Git.
for forbidden in ['runtime', '.env']:
    if (root / forbidden).exists() and forbidden == '.env':
        raise SystemExit('plaintext .env exists at repo root')
# Ensure SOPS files look encrypted.
for p in Path('secrets').glob('*.sops.*'):
    text = p.read_text(errors='ignore')
    if 'sops:' not in text and 'ENC[' not in text:
        raise SystemExit(f'{p} does not look SOPS-encrypted')
# Catch common accidental plaintext secret assignments in tracked non-SOPS files.
secret_assign = re.compile(r'(?i)(api[_-]?key|token|secret|password|private[_-]?key)\s*[:=]\s*([A-Za-z0-9_./+=-]{16,})')
for p in root.rglob('*'):
    if not p.is_file():
        continue
    rel = p.relative_to(root).as_posix()
    if rel.startswith(('.git/', 'runtime/')) or '.sops.' in rel:
        continue
    if p.suffix in {'.png','.jpg','.jpeg','.gif','.tar','.gz','.zip'}:
        continue
    text = p.read_text(errors='ignore')
    for m in secret_assign.finditer(text):
        value = m.group(2)
        if value in {'REDACTED', 'changeme', 'example', 'placeholder'}:
            continue
        raise SystemExit(f'possible plaintext secret in {rel}: {m.group(1)}')
print('validation ok')
PY

if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1; then
  docker compose -f compose/docker-compose.yml --env-file compose/.env.example config >/dev/null
else
  echo "Skipping docker compose config: docker compose not available"
fi
