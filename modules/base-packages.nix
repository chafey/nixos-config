# modules/base-packages.nix
{ pkgs, ... }: {

  environment.systemPackages = with pkgs; [
    wget
    curl
    btop
    fastfetch
    pciutils
  ];
}
