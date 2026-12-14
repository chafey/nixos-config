# modules/cloudflared.nix
{ pkgs, ... }: {

  environment.systemPackages = with pkgs; [
    cloudflared
  ];

  # Systemd service for remote-managed Cloudflare Tunnel
  systemd.services.cloudflare-llm-tunnel = {
    enable = false;
    description = "Cloudflare Tunnel for Local LLM";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];

    serviceConfig = {
      ExecStart = "${pkgs.cloudflared}/bin/cloudflared tunnel --no-autoupdate run --token-file /tmp/cloudflaredtoken";
      Restart = "always";
      RestartSec = "5s";
      User = "nobody";
      Group = "nogroup";

      # Basic systemd sandboxing
      ProtectSystem = "full";
      ProtectHome = true;
      NoNewPrivileges = true;
    };
  };
}
