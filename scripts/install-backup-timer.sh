#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYSTEMD_USER_DIR="$HOME/.config/systemd/user"

if ! command -v restic >/dev/null 2>&1; then
  echo "restic is not installed; attempting apt install via sudo..."
  sudo apt-get update
  sudo apt-get install -y restic
fi

if [ ! -f "$ROOT/runtime/secrets/restic-password" ]; then
  "$ROOT/scripts/decrypt-secrets.sh"
fi

mkdir -p "$SYSTEMD_USER_DIR"
cp "$ROOT/systemd/ai-workflow-backup.service" "$SYSTEMD_USER_DIR/ai-workflow-backup.service"
cp "$ROOT/systemd/ai-workflow-backup.timer" "$SYSTEMD_USER_DIR/ai-workflow-backup.timer"

systemctl --user daemon-reload
systemctl --user enable --now ai-workflow-backup.timer
systemctl --user list-timers ai-workflow-backup.timer --no-pager
