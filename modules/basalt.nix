# modules/basalt.nix
{ pkgs, ... }: {

  # Systemd service for remote-managed Cloudflare Tunnel
  systemd.services.basalt = {
    enable = true;
    description = "Basalt";
    # Start after network is up (use "multi-user.target" if it doesn't need network)
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];

    environment = {
      NIX_PATH = "nixpkgs=${pkgs.path}";
    };
    serviceConfig = {
      # Replace with the actual path to your binary
      ExecStart = ''
        ${pkgs.nix}/bin/nix-shell /home/chafey/aibox/shell.nix --run "/home/chafey/aibox/basalt/bin/basalt serve --config /home/chafey/aibox/config/q38fn.json"
      '';
      #ExecStart = "/home/chafey/src/basalt/basalt/bin/basalt serve --config q38fn.json";

      # Run as a specific user rather than root (recommended)
      User = "chafey";
      Group = "users";

      # Automatically restart if the program crashes
      Restart = "always";
      RestartSec = "5s";

      # Set working directory if your app relies on relative paths
      WorkingDirectory = "/home/chafey/aibox/basalt";
    };
  };

  # enable huge pages and prevent swap thrashing
  boot.kernelParams = [
    "transparent_hugepage=always" # enable huge pages for better AVX512 support with basalt
    "vm.swappiness=1" # discourage swapping applications to swap
    "pcie_aspm=off"  # turn off power management on GPU
  ];

  # enable ld system wide
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [
    stdenv.cc.cc.lib
    zlib
  ];
}
