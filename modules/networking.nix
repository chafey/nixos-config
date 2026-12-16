# modules/networking.nix
{ lib, ... }: {
  options.llm.lanCidr = lib.mkOption {
    type = lib.types.str;
    example = "192.168.1.0/24";
    description = ''
      LAN subnet (CIDR) allowed through the firewall to the LLM service
      ports opened by the basalt, open-webui and caddy modules. Set per
      host in hosts/*/configuration.nix.
    '';
  };

  config = {
    # Enable networking
    networking.networkmanager.enable = true;

    # Firewall on; modules open the ports they own, scoped to llm.lanCidr.
    # SSH (22) is opened automatically by services.openssh.
    networking.firewall.enable = true;
  };
}
