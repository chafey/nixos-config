# modules/firewall.nix
{ pkgs, ... }: {
  # disable firewall
  networking.firewall.enable = false;
}
