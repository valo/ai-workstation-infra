# Workstation recovery runbook

## 1. Base system

Install WSL, Docker, GitHub CLI, SOPS, age, and restic.

```bash
sudo apt-get update
sudo apt-get install -y git docker.io restic age sops python3
```

Authenticate GitHub:

```bash
gh auth login
```

## 2. Restore SOPS identity

Restore the private key matching the public recipient in `secrets/README.md`:

```bash
mkdir -p ~/.config/sops/age
chmod 700 ~/.config/sops/age
$EDITOR ~/.config/sops/age/keys.txt
chmod 600 ~/.config/sops/age/keys.txt
```

## 3. Clone repo and decrypt secrets

```bash
mkdir -p ~/workspace
cd ~/workspace
gh repo clone valo/ai-workstation-infra
cd ai-workstation-infra
./scripts/decrypt-secrets.sh
```

## 4. Restore restic snapshot safely

```bash
RESTORE_TARGET=$HOME/restore-work/ai-workstation-infra ./scripts/restore.sh latest
```

Review restored files before overwriting live files.

## 5. Restore Hermes

Example after review:

```bash
install -d -m 700 ~/.hermes
cp -a "$HOME/restore-work/ai-workstation-infra/home/valentin/.hermes/." ~/.hermes/
chmod 600 ~/.hermes/.env ~/.hermes/auth.json ~/.hermes/config.yaml 2>/dev/null || true
```

Alternatively, restore only config/secrets from decrypted SOPS:

```bash
cp runtime/secrets/hermes/.env ~/.hermes/.env
cp runtime/secrets/hermes/auth.json ~/.hermes/auth.json
```

## 6. Restore Docker services

Start services:

```bash
docker compose -f compose/docker-compose.yml up -d
```

If named volumes are missing and you need to restore raw volume tar snapshots, create the volumes and untar the relevant files from the restored backup dump. Prefer logical database restore for Multica PostgreSQL when available.

## 7. Verify

```bash
./scripts/doctor.sh
hermes doctor
hermes status --all
./scripts/verify-backup.sh
```
