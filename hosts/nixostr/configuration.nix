{ config, pkgs, lib, ... }:
let
  nvidiaPkg = config.hardware.nvidia.package;
in
{
  imports =
    [
    ./hardware-configuration.nix
    ../../modules/efi.nix
    ../../modules/locale.nix
    ../../modules/networking.nix
    ../../modules/secrets.nix
    ../../modules/openssh.nix
    ../../modules/nvme.nix
    ../../modules/base-packages.nix
    ../../modules/vim.nix
    ../../modules/direnv.nix
    ../../modules/user-chafey.nix
    ../../modules/nvidia.nix
    ../../modules/rtxpro6000oc.nix
    ../../modules/openwebui.nix
    ../../modules/basalt-ds4-2xrtxpro6000.nix
    ../../modules/caddy.nix
    ../../modules/litellm.nix
    #../../modules/cloudflared.nix
  ];

  # LAN subnet allowed to reach the LLM service ports (basalt console/API,
  # Open WebUI, Caddy).
  llm.lanCidr = "192.168.0.0/24";

  # set hostname
  networking.hostName = "nixostr";

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "26.11"; # Did you read the comment?

}
