# modules/openssh.nix
{ pkgs, ... }: {
  # Enable the OpenSSH Daemon
  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = false;
    settings.KbdInteractiveAuthentication = false;
  };
}
