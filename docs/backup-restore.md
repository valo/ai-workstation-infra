# Backup and restore

## Backup target

Default restic repository:

```text
/mnt/g/Backups/ai-workstation-infra/restic
```

The repository password is stored in SOPS at `secrets/restic.sops.json` and decrypted to:

```text
runtime/secrets/restic-password
```

## What is backed up

- This repository, including encrypted SOPS files
- `~/.hermes/config.yaml`
- `~/.hermes/.env`
- `~/.hermes/auth.json`
- `~/.hermes/state.db`
- `~/.hermes/skills/`
- `~/.hermes/profiles/`
- `~/.hermes/cron/`
- `~/.hermes/sessions/`
- Multica PostgreSQL logical dump, when `multica-postgres-1` is running
- Docker volume tar snapshots for:
  - `multica_pgdata`
  - `multica_backend_uploads`
  - `hindsight-data`

## Manual backup

```bash
./scripts/decrypt-secrets.sh
./scripts/backup.sh
```

For stricter raw Docker volume consistency, temporarily stop non-Postgres app containers during the volume tar step:

```bash
AIWF_BACKUP_STOP_CONTAINERS=1 ./scripts/backup.sh
```

## Verify backups

```bash
./scripts/verify-backup.sh
```

For a real restore drill:

```bash
RESTORE_TARGET=$HOME/restore-work/ai-workstation-test ./scripts/restore.sh latest
```

## Retention

The backup script keeps:

- 24 hourly snapshots
- 14 daily snapshots
- 8 weekly snapshots
- 12 monthly snapshots

Then it prunes unreferenced data.

## RAID1 note

The G: drive RAID1 array protects against a single disk failure, but it is still local storage. It does not protect against accidental deletion, corruption, theft, or ransomware. For critical recovery, periodically copy the restic repository or a restic snapshot to a second offline/cloud target.
