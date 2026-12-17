# modules/cloudflared.nix
{ pkgs, ... }: {

  environment.systemPackages = with pkgs; [
    cloudflared
  ];

  # Systemd service for remote-managed Cloudflare Tunnel.
  #
  # The tunnel token is decrypted by sops-llm-secrets.service into
  # /run/secrets/cloudflared_token (root-only), then passed to this unit as a
  # systemd credential so the service never reads a world-readable /tmp file.
  systemd.services.cloudflare-llm-tunnel = {
    enable = true;
    description = "Cloudflare Tunnel for Local LLM";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];

    serviceConfig = {
      LoadCredential = [ "token:/run/secrets/cloudflared_token" ];
      ExecStart = "${pkgs.cloudflared}/bin/cloudflared tunnel --no-autoupdate run --token-file %d/token";
      Restart = "always";
      RestartSec = "5s";

      DynamicUser = true;
      UMask = "0077";

      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      ProtectKernelTunables = true;
      ProtectKernelModules = true;
      ProtectControlGroups = true;
      LockPersonality = true;
      RestrictNamespaces = true;
      RestrictSUIDSGID = true;
      SystemCallArchitectures = "native";
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" "AF_NETLINK" ];
      CapabilityBoundingSet = "";
    };
  };
}
