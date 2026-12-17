# nixos-config

NixOS system configuration for the two local-LLM boxes. The basalt engine
itself is built and published by [chafey/aibox](https://github.com/chafey/aibox)
into `/opt/basalt/current`; `modules/basalt-*.nix` snapshot that tree into the
Nix store on every rebuild.

| Host | GPUs | Model (alias) | basalt port |
|---|---|---|---|
| nixosai | 2x RTX 5090 | Qwen3.8-FN (`q38fn`) | 3001 |
| nixostr | 2x RTX Pro 6000 MaxQ | DeepSeek-V4.1 (`ds41`) | 3000 |

Per host: basalt (inference + console) → litellm (router, `127.0.0.1:4000`) →
Caddy (`:8000`, the entry point; tunneled on nixosai) + Open WebUI (`:8080`),
SSH. Clients authenticate to litellm with the bearer master key; Caddy
forwards `Authorization` unchanged, Open WebUI supplies its key from the host
secret, and tunnel users must present the same bearer key. LLM ports are
opened to `llm.lanCidr` only.

## Layout

- `hosts/<host>/configuration.nix` — the real config for that machine
- `hosts/<host>/bootstrap.nix` — fresh-install config: password SSH on,
  firewall off, no services. Replace with the real config once your SSH key is
  installed.
- `hosts/<host>/hardware-configuration.nix` — from `nixos-generate-config`
- `hosts/<host>/switch.sh` / `test.sh` — `nixos-rebuild` against that host's
  `configuration.nix`
- `modules/` — shared modules (basalt service, litellm, caddy, open-webui,
  secrets, nvidia, networking, user, ...)

## New host

1. Install NixOS (BIOS/partition notes in the aibox README), boot the install.
2. Clone and bootstrap:

   ```bash
   nix-shell -p git
   git clone https://github.com/chafey/nixos-config.git ~/src/nixos-config
   sudo ln -ifs ~/src/nixos-config/hosts/<host>/bootstrap.nix /etc/nixos/configuration.nix
   sudo nixos-rebuild switch --upgrade
   ```

3. Copy your SSH public key from the Windows workstation (bootstrap keeps
   password SSH on *only* for this step; if password login for `chafey` fails,
   set a password with `passwd chafey` on the console first):

   ```powershell
   Get-Content "$env:USERPROFILE\.ssh\id_ed25519.pub" | ssh chafey@<host> "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
   ```

4. Switch to the real config (disables password auth) and rebuild. Before the
   rebuild, provision the host secrets described in “Secrets (sops + age)”
   below so litellm/Open WebUI/cloudflared can start:

   ```bash
   cd ~/src/nixos-config/hosts/<host>
   sudo ln -ifs ./configuration.nix /etc/nixos/configuration.nix
   sudo nixos-rebuild switch
   ```

5. Publish basalt and fetch models via the aibox repo (`./install.sh`,
   `./fetch-model.sh`; see its README).
6. Verify: `systemctl status basalt && journalctl -u basalt --no-pager -n 20`,
   then the peer chain: Open WebUI → Caddy → litellm → both basalt hosts.

## Deploying config changes

From the host directory:

```bash
cd ~/src/nixos-config/hosts/<host>
./test.sh    # build only (dry-run of eval + compile)
./switch.sh  # build + activate
```

## Updating basalt (per host)

Follow the aibox "Update loop": bump the submodule → `./build.sh` →
`basalt/bin/basalt doctor` → `sudo ./install.sh` (publishes
`/opt/basalt/<rev>`, GC-roots the store paths the binaries reference) →
`./switch.sh` (snapshots `/opt/basalt/current` into the store and restarts the
service). Rollback: flip `/opt/basalt/current` back to an older rev and
rebuild, or `nixos-rebuild --rollback`.

## Secrets (sops + age)

Plaintext secrets and age private keys never go into this repo or the Nix
store. Sops-encrypted dotenv files *are* checked into git. The rules:

- **One unique age key per host.** Generate it on that host and keep it
  root-only at `/var/lib/secrets/age.key`. Never copy one host's key to another
  host. Back each key up to encrypted, off-host storage as described below;
  losing it makes files encrypted to it unrecoverable.
- **Encrypt only for the hosts that need the secret.** Scope each encrypted
  file's age recipients to the hosts that consume it. A host-only secret such
  as `CLOUDFLARED_TOKEN` is encrypted to that host's public key only. A
  genuinely shared secret can use multiple age recipients or per-host files;
  never use one shared private key for multiple hosts.
- **Commit only encrypted files.** Keep plaintext outside the repo and delete
  it after encrypting.

The current `modules/secrets.nix` decrypts one file per host at
`/var/lib/secrets/secrets.env.enc`, so check in one encrypted file per host:

| Host | Checked-in file | Recipients | Plaintext keys |
|---|---|---|---|
| nixosai | `hosts/nixosai/secrets.env.enc` | nixosai public key only | `LITELLM_MASTER_KEY`, `CLOUDFLARED_TOKEN` |
| nixostr | `hosts/nixostr/secrets.env.enc` | nixostr public key only | `LITELLM_MASTER_KEY` |

Because the shared `LITELLM_MASTER_KEY` is needed on both hosts, it appears in
both host files encrypted to each host's own key; rotate both files when it
changes. If the module is later split into per-scope files, the shared secret
can instead live in one file encrypted to both host public keys, while
`CLOUDFLARED_TOKEN` remains in a nixosai-only file.

No decrypted copy is kept under `/var/lib`. At boot,
`sops-llm-secrets.service` decrypts `/var/lib/secrets/secrets.env.enc` into
root-only `/run/secrets/llm.env` (`LITELLM_MASTER_KEY` and `OPENAI_API_KEY`)
and, when `CLOUDFLARED_TOKEN` is present, `/run/secrets/cloudflared_token` for
the cloudflared service on nixosai.

### Provisioning a host key

Run this only on the host being provisioned. Record the printed public key
(`age1...`) for that host's encryption rules:

```bash
sudo install -d -m 0700 /var/lib/secrets
nix-shell -p age --run 'age-keygen -o /tmp/age.key'
sudo install -m 600 /tmp/age.key /var/lib/secrets/age.key
rm /tmp/age.key
```

Print the public key for an existing setup when needed:

```bash
sudo nix-shell -p age --run 'age-keygen -y /var/lib/secrets/age.key'
```

### Backing up host keys

A host key protects only that host's encrypted files, but losing it makes them
unrecoverable and exposing it compromises them. Treat its backups as
high-value secret material, separate from the server:

- **Encrypt the backup before it leaves the host.** Copy
  `/var/lib/secrets/age.key` only into client-side-encrypted storage, for
  example an `age -p` passphrase-encrypted archive or a password-manager
  attachment protected by a strong account password and 2FA. Never leave a
  plaintext key on USB media, in a cloud drive, in shell history, or in a
  password-manager note. Do not encrypt the backup using a key that exists only
  on the host being backed up.
- **Keep separate, off-host copies.** Maintain at least two encrypted backups
  in different locations, such as an encrypted removable medium in an offline
  safe plus an encrypted copy in a password manager or another secure location.
  A backup stored only on the host does not survive disk loss or compromise.
- **Keep recovery credentials separate.** Store the backup passphrase or
  recovery key separately from the encrypted backup and from the hosts, and use
  distinct credentials per host so one exposed backup does not unlock both.
  Label each archive with the host name and public key, not the private key.
- **Track public keys, not private keys, in the repo.** Record each host's
  `age1...` public key in `.sops.yaml`; public keys are safe to commit.
- **Test restores periodically.** On a trusted workstation, decrypt a backup
  copy to a temporary file, verify `age-keygen -y` prints the expected host
  public key, then securely delete the temporary file. Never overwrite the live
  key on the host during a restore test.
- **Replace keys after compromise or retirement.** Generate a fresh key on the
  host, re-encrypt its files to the new public key, rotate the underlying
  secrets (`LITELLM_MASTER_KEY`, and `CLOUDFLARED_TOKEN` on nixosai), then
  destroy the old backup copies.

Optionally record per-host public keys and path-based recipient rules in a
checked-in `.sops.yaml` (public keys are not secret) so sops selects the right
recipients automatically.

### Creating or rotating encrypted files

On a trusted workstation, keep plaintext outside the repo, encrypt each file
to its host's public key, then delete the plaintext:

```bash
# /tmp/secrets.nixosai.env contains LITELLM_MASTER_KEY and CLOUDFLARED_TOKEN
nix-shell -p sops --run 'sops encrypt --input-type dotenv --output-type dotenv --age <nixosai-age1-pubkey> /tmp/secrets.nixosai.env' \
  > hosts/nixosai/secrets.env.enc

# /tmp/secrets.nixostr.env contains LITELLM_MASTER_KEY only
nix-shell -p sops --run 'sops encrypt --input-type dotenv --output-type dotenv --age <nixostr-age1-pubkey> /tmp/secrets.nixostr.env' \
  > hosts/nixostr/secrets.env.enc

rm /tmp/secrets.nixosai.env /tmp/secrets.nixostr.env
```

Commit the encrypted files, pull them on each host, install that host's file at
the root-only runtime path, and restart the consumers:

```bash
# on each host, from the repo checkout
sudo install -m 600 ~/src/nixos-config/hosts/<host>/secrets.env.enc /var/lib/secrets/secrets.env.enc
sudo systemctl restart sops-llm-secrets
sudo systemctl restart litellm open-webui
# nixosai:
sudo systemctl restart cloudflare-llm-tunnel
```

Generate a new, strong `LITELLM_MASTER_KEY`; the former hardcoded value is in
git history and must not be reused. When replacing or removing a host key,
also rotate the underlying plaintext secrets: re-encrypting a file to new
recipients does not invalidate old ciphertext that remains in git history.

Caddy forwards client Authorization headers unchanged, so LAN API clients,
Open WebUI (through `OPENAI_API_KEY`), and tunnel clients must present a valid
`Authorization: Bearer <LITELLM_MASTER_KEY>`. Open WebUI runs with
`ENABLE_PERSISTENT_CONFIG=False` so its `webui.db` config table cannot override
the sops-provided `OPENAI_API_KEY`/`OPENAI_API_BASE_URL` after key rotation.
