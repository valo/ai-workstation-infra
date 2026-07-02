# Hermes local configuration

Hermes is installed directly on WSL, not via this Docker Compose stack.

Authoritative live paths:

- `~/.hermes/config.yaml` — main config
- `~/.hermes/.env` — plaintext local API keys, encrypted in `secrets/hermes.env.sops.env`
- `~/.hermes/auth.json` — OAuth/credential pool state, encrypted in `secrets/hermes-auth.sops.json`
- `~/.hermes/state.db` — local session/message SQLite state, backed up by restic
- `~/.hermes/sessions/` — JSON session transcripts, backed up by restic
- `~/.hermes/skills/` — local skills, backed up by restic and optionally copied into repo later when intentionally promoted
- `~/.hermes/cron/` — scheduled Hermes jobs, backed up by restic

`hermes/config.yaml` is a sanitized snapshot for review and recovery guidance. Restore real secret material with:

```bash
./scripts/decrypt-secrets.sh
```

Then copy/review the decrypted files under `runtime/secrets/hermes/` before overwriting live Hermes files.
