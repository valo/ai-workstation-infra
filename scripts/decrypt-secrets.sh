#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNTIME="$ROOT/runtime/secrets"
ENV_DIR="$RUNTIME/env"
HERMES_DIR="$RUNTIME/hermes"

mkdir -p "$ENV_DIR" "$HERMES_DIR"
chmod 700 "$ROOT/runtime" "$RUNTIME" "$ENV_DIR" "$HERMES_DIR" 2>/dev/null || true

require() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "Missing required command: $1" >&2
    exit 1
  }
}

require sops
require python3

sops -d "$ROOT/secrets/hermes.env.sops.env" > "$HERMES_DIR/.env"
sops -d "$ROOT/secrets/hermes-auth.sops.json" > "$HERMES_DIR/auth.json"
sops -d "$ROOT/secrets/restic.sops.json" | python3 -c 'import json,sys; print(json.load(sys.stdin)["RESTIC_PASSWORD"])' > "$RUNTIME/restic-password"
sops -d "$ROOT/secrets/docker-env.sops.json" > "$RUNTIME/docker-env.json"

python3 - "$RUNTIME/docker-env.json" "$ENV_DIR" <<'PY'
import json, pathlib, sys
src = pathlib.Path(sys.argv[1])
out = pathlib.Path(sys.argv[2])
data = json.loads(src.read_text())
name_map = {
    "multica_frontend": "multica-frontend.env",
    "multica_backend": "multica-backend.env",
    "multica_postgres": "multica-postgres.env",
    "hindsight": "hindsight.env",
}
for key, filename in name_map.items():
    env = data.get(key, {}) or {}
    lines = []
    for k in sorted(env):
        v = str(env[k]).replace("\n", "\\n")
        lines.append(f"{k}={v}")
    path = out / filename
    path.write_text("\n".join(lines) + ("\n" if lines else ""))
    path.chmod(0o600)
PY

chmod 600 "$HERMES_DIR/.env" "$HERMES_DIR/auth.json" "$RUNTIME/restic-password" "$RUNTIME/docker-env.json"

cat <<EOF
Decrypted runtime secrets to:
  $RUNTIME

Nothing under runtime/ should be committed.
EOF
