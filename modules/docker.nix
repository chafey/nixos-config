# modules/nvidia.nix
{ pkgs, ... }: {
  # Enable Docker
  virtualisation.docker.enable = true;
}
