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
SSH. LLM ports are opened to `llm.lanCidr` only.

## Layout

- `hosts/<host>/configuration.nix` — the real config for that machine
- `hosts/<host>/bootstrap.nix` — fresh-install config: password SSH on,
  firewall off, no services. Replace with the real config once your SSH key is
  installed.
- `hosts/<host>/hardware-configuration.nix` — from `nixos-generate-config`
- `hosts/<host>/switch.sh` / `test.sh` — `nixos-rebuild` against that host's
  `configuration.nix`
- `modules/` — shared modules (basalt service, litellm, caddy, open-webui,
  nvidia, networking, user, ...)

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

4. Switch to the real config (disables password auth) and rebuild:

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

## TODO

- Secrets: cloudflared token (currently a hand-made `/tmp` file) and the
  litellm master key (plaintext in this repo — rotate it) → agenix/sops.
- Edge auth for the cloudflared tunnel route: Cloudflare Access in front of
  Caddy `:8000` (basalt has no API key by choice, so the edge is the only gate).
- Basalt sandbox leftovers: `SystemCallFilter` / `MemoryDenyWriteExecute` /
  `RestrictRealtime` still commented in `modules/basalt-*.nix` — enable one per
  rebuild, watch `journalctl -u basalt`.
- Review/update vim settings.
