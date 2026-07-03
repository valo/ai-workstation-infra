#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SNAPSHOT="${1:-latest}"
TARGET="${RESTORE_TARGET:-$HOME/restore-work/ai-workstation-infra}"

export RESTIC_REPOSITORY="${RESTIC_REPOSITORY:-/mnt/g/Backups/ai-workstation-infra/restic}"
export RESTIC_PASSWORD_FILE="${RESTIC_PASSWORD_FILE:-$ROOT/runtime/secrets/restic-password}"

if [ ! -f "$RESTIC_PASSWORD_FILE" ]; then
  echo "Missing restic password file: $RESTIC_PASSWORD_FILE" >&2
  echo "Run ./scripts/decrypt-secrets.sh first." >&2
  exit 1
fi

mkdir -p "$TARGET"
restic restore "$SNAPSHOT" --target "$TARGET"

cat <<EOF
Restored snapshot '$SNAPSHOT' to:
  $TARGET

This script does not overwrite live ~/.hermes or Docker volumes automatically.
Review restored files first, then follow docs/recovery.md.
EOF
