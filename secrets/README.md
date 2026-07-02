
# Secrets

This directory contains SOPS-encrypted secrets only. The repository is public, so never commit plaintext secrets.

Configured age recipient:

```text
age1cn3uwnrax9m57wule43lp0t4dcx4ua8ae5tsm3avz25sp37us3ysl9ee6x
```

The private age key is expected at:

```text
~/.config/sops/age/keys.txt
```

Encrypted files:

- `hermes.env.sops.env` — encrypted copy of `~/.hermes/.env`
- `hermes-auth.sops.json` — encrypted copy of `~/.hermes/auth.json`
- `docker-env.sops.json` — encrypted environment values inferred from running Docker containers
- `restic.sops.json` — encrypted restic repository password

Decrypt locally with:

```bash
./scripts/decrypt-secrets.sh
```

Plaintext output is written under `runtime/secrets/`, which is gitignored.
