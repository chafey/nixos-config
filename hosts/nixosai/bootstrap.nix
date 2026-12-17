# Bootstrap configuration for nixosai: initial NixOS install only.
# - ssh password auth stays enabled (nixpkgs default) so you can copy your
#   key from windows
# - firewall off, no llm services yet
# After copying your ssh key, switch to ./configuration.nix (which imports
# modules/openssh.nix and turns password auth off).
# Based on hosts/nixostr/bootstrap.nix (trimmed to what a headless bootstrap
# actually needs).

{ config, pkgs, ... }:

{
  imports =
    [ # Include the results of the hardware scan.
    ./hardware-configuration.nix
    ../../modules/vim.nix
  ];

  # enable huge pages and prevent swap thrashing
  boot.kernelParams = [
    "transparent_hugepage=always" # enable huge pages for better AVX512 support with basalt
    "vm.swappiness=1" # discourage swapping applications to swap
    "pcie_aspm=off"  # turn off power management on GPU
  ];

  # disable firewall
  networking.firewall.enable = false;

  # prevent auto suspend
  services.displayManager.gdm.autoSuspend = false;

  # enable ld system wide (lets you run basalt manually before the real config)
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [
    stdenv.cc.cc.lib
    zlib
  ];

  # nvidia
  hardware.graphics.enable = true;
  services.xserver.videoDrivers = ["nvidia"];
  hardware.nvidia.open = true;

  # Enable the OpenSSH Daemon
  services.openssh = {
    enable = true;
  };

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "nixosai";
  networking.networkmanager.enable = true;

  # Set your time zone.
  time.timeZone = "America/Chicago";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # Define a user account. Set a password with ‘passwd’ if you need ssh
  # password login to copy your key; the real config disables password auth.
  users.users."chafey" = {
    isNormalUser = true;
    description = "Chris Hafey";
    extraGroups = [ "networkmanager" "wheel" "docker"];
  };

  # Direnv
  programs.direnv.enable = true;

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  environment.systemPackages = with pkgs; [
    git
    wget
    curl
  ];

  system.stateVersion = "26.11";
}
