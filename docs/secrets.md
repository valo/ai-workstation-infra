# Secrets management

Secrets are encrypted with SOPS + age and committed as ciphertext because this repository is public.

## Edit a secret

```bash
sops secrets/docker-env.sops.json
sops secrets/hermes.env.sops.env
sops secrets/hermes-auth.sops.json
sops secrets/restic.sops.json
```

## Decrypt locally

```bash
./scripts/decrypt-secrets.sh
```

Plaintext output is written to `runtime/secrets/` and is ignored by Git.

## Rotate age recipient

1. Generate or import the new age recipient.
2. Update `.sops.yaml`.
3. Re-encrypt files:

```bash
sops updatekeys secrets/*.sops.*
```

Do not edit encrypted key names blindly if you cannot decrypt and re-encrypt with the right identity.
