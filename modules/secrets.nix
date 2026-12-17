# modules/secrets.nix
#
# Decrypts a host-local sops-encrypted dotenv file at boot using an age key
# that never lives in this repo or in the Nix store. The decrypted output is
# split into per-service files under /run/secrets:
#
#   /run/secrets/llm.env         - LITELLM_MASTER_KEY + OPENAI_API_KEY
#   /run/secrets/cloudflared_token - CLOUDFLARED_TOKEN (if present)
#
# Litellm and Open WebUI read /run/secrets/llm.env via systemd EnvironmentFile
# (systemd reads it as root before dropping privileges); cloudflared receives
# its token through LoadCredential.
{ config, lib, pkgs, ... }:

let
  cfg = config.llm.secrets;

  decryptScript = pkgs.writeShellScript "decrypt-llm-secrets" ''
    set -euo pipefail
    umask 077

    ${pkgs.coreutils}/bin/install -d -m 0700 /run/secrets
    ${pkgs.coreutils}/bin/chmod 0700 /run/secrets

    masterTmp=$(${pkgs.coreutils}/bin/mktemp /run/secrets/.secrets.XXXXXX)
    llmTmp=$(${pkgs.coreutils}/bin/mktemp /run/secrets/.llm.XXXXXX)
    tokenTmp=$(${pkgs.coreutils}/bin/mktemp /run/secrets/.token.XXXXXX)

    trap '${pkgs.coreutils}/bin/rm -f "$masterTmp" "$llmTmp" "$tokenTmp"' EXIT

    ${pkgs.sops}/bin/sops --decrypt --input-type dotenv --output-type dotenv ${lib.escapeShellArg cfg.encryptedFile} > "$masterTmp"
    ${pkgs.coreutils}/bin/chmod 0600 "$masterTmp"

    have_master=0
    while IFS='=' read -r key value; do
      case "$key" in
        LITELLM_MASTER_KEY)
          printf 'LITELLM_MASTER_KEY=%s\nOPENAI_API_KEY=%s\n' "$value" "$value" >> "$llmTmp"
          have_master=1
          ;;
        CLOUDFLARED_TOKEN)
          printf '%s\n' "$value" > "$tokenTmp"
          ;;
      esac
    done < "$masterTmp"

    if [ "$have_master" != 1 ]; then
      echo "secrets: LITELLM_MASTER_KEY is required in the encrypted secrets file" >&2
      exit 1
    fi

    ${pkgs.coreutils}/bin/chmod 0600 "$llmTmp"
    ${pkgs.coreutils}/bin/mv -f "$llmTmp" /run/secrets/llm.env

    if [ -s "$tokenTmp" ]; then
      ${pkgs.coreutils}/bin/chmod 0600 "$tokenTmp"
      ${pkgs.coreutils}/bin/mv -f "$tokenTmp" /run/secrets/cloudflared_token
    fi
  '';
in
{
  options.llm.secrets = {
    encryptedFile = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/secrets/secrets.env.enc";
      description = ''
        Root-managed sops-encrypted dotenv file with LITELLM_MASTER_KEY and,
        on hosts running cloudflared, CLOUDFLARED_TOKEN.
      '';
    };
    ageKeyFile = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/secrets/age.key";
      description = ''
        Root-only age private key file used by sops to decrypt encryptedFile.
      '';
    };
  };

  config = {
    systemd.services.sops-llm-secrets = {
      description = "Decrypt host-local sops secrets for LLM services";
      wantedBy = [ "multi-user.target" ];
      after = [ "local-fs.target" ];
      before = [ "litellm.service" "open-webui.service" ]
        ++ lib.optional (config.systemd.services ? cloudflare-llm-tunnel) "cloudflare-llm-tunnel.service";

      environment.SOPS_AGE_KEY_FILE = cfg.ageKeyFile;

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        UMask = "0077";
        ExecStart = decryptScript;

        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectHome = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        LockPersonality = true;
        RestrictSUIDSGID = true;
        SystemCallArchitectures = "native";
      };
    };
  };
}
