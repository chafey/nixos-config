# modules/basalt-ds4-2xrtxpro6000.nix
{ config, pkgs, ... }: {

  # Local basalt inference server (serves the console UI on the API port)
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
      # NOTE: host allowlist — console is browsed by hostname and the peer
      # host's litellm connects as nixostr:3000 too. If you ever browse via
      # mDNS (nixostr.local) or by IP, add matching --allowed-host entries.
      # Flag syntax assumed repeatable (llama.cpp-style); confirm with
      # `basalt serve --help | grep -i allowed-host`.
      ExecStart = ''
        ${pkgs.nix}/bin/nix-shell /home/chafey/aibox/shell.nix --run \
        "/home/chafey/aibox/basalt/bin/basalt serve \
        --model /home/chafey/aibox/models/DeepSeek-V4.1-Flash-1214-UD-IQ1_M.basalt \
        --alias ds41 \
        --gpu 0,1 \
        --gpu-mode peer \
        --kv fp8 \
        --max-context 1048576 \
        --vision dynamic \
        --vram-reserve-mib 1024 \
        --ram-reserve-mib 4096 \
        --ple-io ram \
        --host 0.0.0.0 \
        --port 3000 \
        --allowed-host nixostr --allowed-host nixostr:3000 \
        --allowed-host localhost --allowed-host localhost:3000 \
        --allowed-host 127.0.0.1 --allowed-host 127.0.0.1:3000 \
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

      # Baseline sandboxing, kept compatible with the nix-shell ExecStart.
      # ProtectHome is deliberately omitted: the model files live under /home.
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectKernelModules = true;
      ProtectControlGroups = true;
      LockPersonality = true;
      RestrictSUIDSGID = true;
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" "AF_NETLINK" ];

      # Tighter options — enable one at a time once ExecStart no longer
      # shells through nix-shell (nix evaluation may need them):
      # RestrictNamespaces = true;
      # SystemCallFilter = [ "@system-service" ];
      # MemoryDenyWriteExecute = true;
    };
  };

  # Basalt console + API: LAN only (covers console browsing and the peer
  # host's litellm). Ports must stay in sync with --port above.
  networking.firewall.extraCommands = ''
    iptables -A nixos-fw -p tcp -s ${config.llm.lanCidr} --dport 3000 -j nixos-fw-accept
  '';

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
