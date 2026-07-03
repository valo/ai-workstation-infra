#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

check_cmd() {
  if command -v "$1" >/dev/null 2>&1; then
    printf 'ok: %s -> %s\n' "$1" "$(command -v "$1")"
  else
    printf 'missing: %s\n' "$1"
  fi
}

for cmd in git gh docker restic sops age age-keygen python3 systemctl; do
  check_cmd "$cmd"
done

printf '\nMounts:\n'
if [ -d /mnt/g ]; then
  df -h /mnt/g
else
  echo "missing: /mnt/g"
fi

printf '\nDocker containers:\n'
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}' 2>/dev/null || true

printf '\nDocker volumes:\n'
docker volume ls --format '{{.Name}}' 2>/dev/null | grep -E '^(multica_pgdata|multica_backend_uploads|hindsight-data)$' || true

printf '\nHermes:\n'
if command -v hermes >/dev/null 2>&1; then
  hermes --version || true
fi
for p in "$HOME/.hermes/config.yaml" "$HOME/.hermes/.env" "$HOME/.hermes/auth.json" "$HOME/.hermes/state.db"; do
  [ -e "$p" ] && stat -c '%F %a %U:%G %s %n' "$p" || echo "missing: $p"
done

printf '\nRepo validation:\n'
"$ROOT/scripts/validate.sh"
