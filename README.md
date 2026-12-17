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

Secrets are no longer stored in this repo or in Nix store paths. Each host
holds a root-only age key at `/var/lib/secrets/age.key` and a `sops`-encrypted
dotenv file at `/var/lib/secrets/secrets.env.enc`. No decrypted copy is kept
under `/var/lib`; at boot, `sops-llm-secrets.service` decrypts that file into
root-only `/run/secrets/llm.env` (`LITELLM_MASTER_KEY` and `OPENAI_API_KEY`)
and, when
`CLOUDFLARED_TOKEN` is present, `/run/secrets/cloudflared_token` for the
cloudflared service on nixosai.

The plaintext input (used only on the trusted workstation to produce the
encrypted file) must contain at least:

```dotenv
LITELLM_MASTER_KEY=sk-...
CLOUDFLARED_TOKEN=...   # nixosai only
```

Create the age key on the host and encrypt the secrets on a trusted
workstation; remove the plaintext copy afterwards:

```bash
# on each host
sudo install -d -m 0700 /var/lib/secrets
nix-shell -p age --run 'age-keygen -o /tmp/age.key'   # record the printed public key (age1...)
sudo install -m 600 /tmp/age.key /var/lib/secrets/age.key
rm /tmp/age.key

# on a trusted workstation, with secrets.env containing the lines above
nix-shell -p sops --run 'sops --encrypt --age <age1-pubkey> secrets.env > secrets.env.enc'
scp secrets.env.enc <host>:/tmp/
ssh <host> "sudo install -m 600 /tmp/secrets.env.enc /var/lib/secrets/secrets.env.enc && rm /tmp/secrets.env.enc"
rm secrets.env
```

Generate a new, strong `LITELLM_MASTER_KEY`; the former hardcoded value is in
git history and must not be reused. After changing secrets or keys, restart
the services that consume them:

```bash
sudo systemctl restart sops-llm-secrets
sudo systemctl restart litellm open-webui
# nixosai:
sudo systemctl restart cloudflare-llm-tunnel
```

Caddy forwards client Authorization headers unchanged, so LAN API clients,
Open WebUI (through `OPENAI_API_KEY`), and tunnel clients must present a valid
`Authorization: Bearer <LITELLM_MASTER_KEY>`. Open WebUI runs with
`ENABLE_PERSISTENT_CONFIG=False` so its `webui.db` config table cannot override
the sops-provided `OPENAI_API_KEY`/`OPENAI_API_BASE_URL` after key rotation.

## TODO

- Rotate the old hardcoded litellm master key and scrub it from git history.
- Edge auth for the cloudflared tunnel route: add Cloudflare Access in front of
  Caddy `:8000` as defense-in-depth. The tunnel is no longer unauthenticated at
  the API layer (clients must present the litellm bearer key), but Access still
  protects the route itself.
- Basalt sandbox leftovers: `SystemCallFilter` / `MemoryDenyWriteExecute` /
  `RestrictRealtime` still commented in `modules/basalt-*.nix` — enable one per
  rebuild, watch `journalctl -u basalt`.
- Review/update vim settings.
