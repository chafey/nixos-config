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
}
