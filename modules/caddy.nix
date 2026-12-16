{ config, pkgs, ... }:

{
  services.caddy = {
    enable = true;
    virtualHosts.":8000".extraConfig = ''
      reverse_proxy 127.0.0.1:4000 {
        header_up Authorization "Bearer sk-local-proxy-key"
      }
    '';
  };

  # Caddy fronts litellm for LAN clients (open-webui and direct API users).
  networking.firewall.extraCommands = ''
    iptables -A nixos-fw -p tcp -s ${config.llm.lanCidr} --dport 8000 -j nixos-fw-accept
  '';
}
