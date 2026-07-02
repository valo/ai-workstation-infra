#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export RESTIC_REPOSITORY="${RESTIC_REPOSITORY:-/mnt/g/Backups/ai-workstation-infra/restic}"
export RESTIC_PASSWORD_FILE="${RESTIC_PASSWORD_FILE:-$ROOT/runtime/secrets/restic-password}"

command -v restic >/dev/null 2>&1 || { echo "restic is not installed" >&2; exit 1; }
[ -f "$RESTIC_PASSWORD_FILE" ] || { echo "Missing $RESTIC_PASSWORD_FILE; run ./scripts/decrypt-secrets.sh" >&2; exit 1; }

restic snapshots --tag ai-workstation
restic check
