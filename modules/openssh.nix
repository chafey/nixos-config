# modules/openssh.nix
{ config, ... }: {
  # Enable the OpenSSH Daemon
  services.openssh = {
    enable = true;
    # Only expose SSH to the configured LAN subnet via the rule below.
    openFirewall = false;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AllowUsers = [ "chafey" ];
      MaxAuthTries = 3;
      LoginGraceTime = 30;
      X11Forwarding = false;
    };
  };

  networking.firewall.extraCommands = ''
    iptables -A nixos-fw -p tcp -s ${config.llm.lanCidr} --dport 22 -j nixos-fw-accept
  '';
}
