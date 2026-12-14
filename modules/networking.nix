# modules/networking.nix
{ pkgs, ... }: {
  # Enable networking
  networking.networkmanager.enable = true;
}
