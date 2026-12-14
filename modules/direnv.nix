# modules/direnv.nix
{ pkgs, ... }: {
  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # Keep the NVIDIA driver state loaded on your headless server
  hardware.nvidia.nvidiaPersistenced = true;

  # nvidia
  hardware.graphics.enable = true;
  services.xserver.videoDrivers = ["nvidia"];
  hardware.nvidia.open = true;# modules/nvidia.nix
}
