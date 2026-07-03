#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUNTIME="$ROOT/runtime"
SECRETS="$RUNTIME/secrets"
DUMP_DIR="$RUNTIME/backups/latest-dumps"
LOCK="$RUNTIME/backups/backup.lock"

export RESTIC_REPOSITORY="${RESTIC_REPOSITORY:-/mnt/g/Backups/ai-workstation-infra/restic}"
export RESTIC_PASSWORD_FILE="${RESTIC_PASSWORD_FILE:-$SECRETS/restic-password}"

require() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "Missing required command: $1" >&2
    exit 1
  }
}

require restic
require docker
require python3
require flock

if [ ! -d /mnt/g ]; then
  echo "G: drive is not mounted at /mnt/g" >&2
  exit 1
fi

if [ ! -f "$RESTIC_PASSWORD_FILE" ]; then
  echo "Missing restic password file: $RESTIC_PASSWORD_FILE" >&2
  echo "Run ./scripts/decrypt-secrets.sh first." >&2
  exit 1
fi

mkdir -p "$DUMP_DIR" "$(dirname "$LOCK")" "$RESTIC_REPOSITORY"
chmod 700 "$RUNTIME" "$SECRETS" "$(dirname "$LOCK")" 2>/dev/null || true

exec 9>"$LOCK"
flock -n 9 || {
  echo "Another backup is already running." >&2
  exit 1
}

rm -rf "$DUMP_DIR"
mkdir -p "$DUMP_DIR/docker-volumes"

# Record non-secret inventory useful during restore.
{
  echo "timestamp_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "host=$(hostname)"
  echo "user=$(id -un)"
  echo
  echo "docker_containers="
  docker ps --format '{{.Names}} {{.Image}} {{.Status}}' || true
  echo
  echo "docker_volumes="
  docker volume ls --format '{{.Name}}' || true
  echo
  echo "hermes="
  if command -v hermes >/dev/null 2>&1; then
    hermes --version || true
  fi
} > "$DUMP_DIR/inventory.txt"

# Logical dump for Multica Postgres when the live container exists.
if docker inspect multica-postgres-1 >/dev/null 2>&1; then
  echo "Creating Multica PostgreSQL logical dump..."
  python3 - > "$DUMP_DIR/multica-postgres-env.json" <<'PY'
import json, subprocess
raw = subprocess.check_output(['docker','inspect','multica-postgres-1','--format','{{json .Config.Env}}'], text=True)
env = {}
for item in json.loads(raw):
    if '=' in item:
        k, v = item.split('=', 1)
        if k.startswith('POSTGRES_'):
            env[k] = v
print(json.dumps(env))
PY
  PGUSER=$(python3 -c 'import json; d=json.load(open("'"$DUMP_DIR"'/multica-postgres-env.json")); print(d.get("POSTGRES_USER","postgres"))')
  PGPASSWORD=$(python3 -c 'import json; d=json.load(open("'"$DUMP_DIR"'/multica-postgres-env.json")); print(d.get("POSTGRES_PASSWORD",""))')
  rm -f "$DUMP_DIR/multica-postgres-env.json"
  docker exec -e PGPASSWORD="$PGPASSWORD" multica-postgres-1 pg_dumpall -U "$PGUSER" > "$DUMP_DIR/multica-postgres.sql"
  sha256sum "$DUMP_DIR/multica-postgres.sql" > "$DUMP_DIR/multica-postgres.sql.sha256"
fi

# Optional: stop containers briefly before raw volume tar snapshots for consistency.
# Default is no downtime; set AIWF_BACKUP_STOP_CONTAINERS=1 for stricter snapshots.
STOPPED=()
if [ "${AIWF_BACKUP_STOP_CONTAINERS:-0}" = "1" ]; then
  for c in hindsight multica-backend-1 multica-frontend-1; do
    if docker inspect "$c" >/dev/null 2>&1 && [ "$(docker inspect -f '{{.State.Running}}' "$c")" = "true" ]; then
      echo "Stopping $c for consistent volume backup..."
      docker stop "$c" >/dev/null
      STOPPED+=("$c")
    fi
  done
fi

cleanup() {
  if [ "${#STOPPED[@]}" -gt 0 ]; then
    for (( i=${#STOPPED[@]}-1; i>=0; i-- )); do
      docker start "${STOPPED[$i]}" >/dev/null || true
    done
  fi
}
trap cleanup EXIT

for volume in multica_pgdata multica_backend_uploads hindsight-data; do
  if docker volume inspect "$volume" >/dev/null 2>&1; then
    echo "Creating raw Docker volume tar snapshot for $volume..."
    docker run --rm \
      -v "$volume:/source:ro" \
      -v "$DUMP_DIR/docker-volumes:/backup" \
      busybox:1.36 \
      sh -c "cd /source && tar cf /backup/$volume.tar ."
    sha256sum "$DUMP_DIR/docker-volumes/$volume.tar" > "$DUMP_DIR/docker-volumes/$volume.tar.sha256"
  fi
done

if ! restic snapshots >/dev/null 2>&1; then
  restic init
fi

SOURCES=(
  "$ROOT"
  "$DUMP_DIR"
)

for path in \
  "$HOME/.hermes/config.yaml" \
  "$HOME/.hermes/.env" \
  "$HOME/.hermes/auth.json" \
  "$HOME/.hermes/state.db" \
  "$HOME/.hermes/skills" \
  "$HOME/.hermes/profiles" \
  "$HOME/.hermes/cron" \
  "$HOME/.hermes/sessions"; do
  [ -e "$path" ] && SOURCES+=("$path")
done

restic backup "${SOURCES[@]}" \
  --exclude "$ROOT/.git" \
  --exclude "$ROOT/runtime/backups/backup.lock" \
  --exclude "$HOME/.hermes/logs" \
  --tag ai-workstation \
  --tag wsl \
  --tag hermes-multica-hindsight

restic forget \
  --tag ai-workstation \
  --keep-hourly 24 \
  --keep-daily 14 \
  --keep-weekly 8 \
  --keep-monthly 12 \
  --prune

restic check --read-data-subset=1/20

echo "Backup completed successfully."
