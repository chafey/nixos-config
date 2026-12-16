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

#        --gpu-share 1,1 \
#  --gpu-mode peer \
#  --ple-io ram \

    serviceConfig = {
      # Replace with the actual path to your binary
      ExecStart = ''
        ${pkgs.nix}/bin/nix-shell /home/chafey/aibox/shell.nix --run \
        "/home/chafey/aibox/basalt/bin/basalt serve \
        --model /home/chafey/aibox/models/Qwen3.8-FN-NVFP4-DQ6_K.basalt \
        --alias q38fn \
        --gpu 0,1 \
        --gpu-mode peer \
        --kv int8 \
        --max-context 262144 \
        --max-running 4 \
        --vision dynamic \
        --prefill-cpu-share 0.65 \
        --spec 7 \
        --resident-experts \
        --vram-reserve-mib 700 \
        --host 0.0.0.0 \
        --port 4001 \
        --allowed-host \"*\" \
        "
      '';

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
