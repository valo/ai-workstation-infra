# AI Workstation Infrastructure

Configuration-as-code and recovery tooling for Val's local AI workflow:

- Hermes Agent installed directly in WSL
- Multica running in Docker
- Hindsight running in Docker
- SOPS + age for long-lived secrets in this public repository
- Restic backups to the local G: drive RAID1 array mounted in WSL at `/mnt/g`

This repository intentionally separates reproducible configuration from runtime data:

- Git stores the recovery scripts, Compose shape, sanitized config, docs, and encrypted SOPS secrets.
- Restic stores live runtime state: Hermes sessions/state, Docker volumes, logical database dumps, and runtime secrets.

## Current local assumptions

- GitHub owner: `valo`
- Repo: `valo/ai-workstation-infra`
- SOPS age recipient: `age1cn3uwnrax9m57wule43lp0t4dcx4ua8ae5tsm3avz25sp37us3ysl9ee6x`
- Backup destination: `/mnt/g/Backups/ai-workstation-infra/restic`
- Running Docker containers inferred during bootstrap:
  - `multica-frontend-1`
  - `multica-backend-1`
  - `multica-postgres-1`
  - `hindsight`
- Docker volumes inferred during bootstrap:
  - `multica_pgdata`
  - `multica_backend_uploads`
  - `hindsight-data`

## First-time setup on a restored workstation

1. Install prerequisites:

   ```bash
   sudo apt-get update
   sudo apt-get install -y git docker.io restic age sops
   ```

2. Restore or create the SOPS age identity:

   ```bash
   mkdir -p ~/.config/sops/age
   chmod 700 ~/.config/sops/age
   # Put the private key matching age1cn3uwnrax9m57wule43lp0t4dcx4ua8ae5tsm3avz25sp37us3ysl9ee6x here:
   $EDITOR ~/.config/sops/age/keys.txt
   chmod 600 ~/.config/sops/age/keys.txt
   ```

3. Clone this repository:

   ```bash
   git clone https://github.com/valo/ai-workstation-infra.git ~/workspace/ai-workstation-infra
   cd ~/workspace/ai-workstation-infra
   ```

4. Decrypt local runtime secrets:

   ```bash
   ./scripts/decrypt-secrets.sh
   ```

5. Start Docker services if needed:

   ```bash
   docker compose -f compose/docker-compose.yml up -d
   ```

6. Restore data from restic if this is a disaster recovery event:

   ```bash
   ./scripts/restore.sh latest
   ```

7. Verify the workstation:

   ```bash
   ./scripts/doctor.sh
   ./scripts/verify-backup.sh
   hermes doctor
   hermes status --all
   ```

## Regular backups

The systemd user timer is defined in `systemd/ai-workflow-backup.timer` and installed with:

```bash
./scripts/install-backup-timer.sh
```

The backup script is:

```bash
./scripts/backup.sh
```

It creates logical dumps where possible, captures Docker named volumes into local tar snapshots, and stores everything in encrypted restic snapshots on `/mnt/g`.

## Secrets policy

Plaintext secrets are never committed. Encrypted SOPS files live under `secrets/`.

Committed encrypted files:

- `secrets/hermes.env.sops.env`
- `secrets/hermes-auth.sops.json`
- `secrets/docker-env.sops.json`
- `secrets/restic.sops.json`

Local decrypted output goes under `runtime/`, which is gitignored.
