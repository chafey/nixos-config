{ config, pkgs, ... }:

{
  services.caddy = {
    enable = true;
    virtualHosts.":8000".extraConfig = ''
      reverse_proxy 127.0.0.1:4000
    '';
  };

  # Caddy fronts litellm for LAN clients (open-webui and direct API users).
  # It no longer injects a master key: clients (including Open WebUI and
  # tunnel users) must present their own Authorization bearer header, which
  # litellm validates.
  networking.firewall.extraCommands = ''
    iptables -A nixos-fw -p tcp -s ${config.llm.lanCidr} --dport 8000 -j nixos-fw-accept
  '';
}
