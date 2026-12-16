# modules/basalt-q38fn-2x5090.nix
{ config, pkgs, lib, ... }:

let
  # basalt is built from the aibox submodule (~/aibox/build.sh) and published
  # by ~/aibox/install.sh to the root-owned /opt/basalt/<rev>, with
  # /opt/basalt/current -> latest. Snapshot that published tree into the store
  # at build time so the service runs from a read-only store path; service
  # state stays under /srv/basalt and nothing is read from any home dir
  # (ProtectHome=strict). After a basalt update: build.sh, sudo install.sh,
  # then nixos-rebuild switch — the rebuild is what redeploys the service.
  #
  # The snapshot lists the published components explicitly instead of
  # copying /opt/basalt/current itself: a path literal whose *final*
  # component is a symlink gets snapshotted as a symlink object that dangles
  # inside the build sandbox. Intermediates are fine (traversed, not
  # snapshotted). This list mirrors install.sh's published runtime set.
  published = p: builtins.path { path = p; name = "basalt-${builtins.baseNameOf p}"; };
  basalt = pkgs.runCommand "basalt" { } ''
    mkdir -p $out
    cp -r --no-preserve=ownership ${published /opt/basalt/current/bin} $out/bin
    cp -r --no-preserve=ownership ${published /opt/basalt/current/serve} $out/serve
    cp -r --no-preserve=ownership ${published /opt/basalt/current/tools} $out/tools
    cp -r --no-preserve=ownership ${published /opt/basalt/current/data} $out/data
    cp -r --no-preserve=ownership ${published /opt/basalt/current/.venv} $out/.venv
    # Files must be copied with explicit destinations: a bare `cp SRC $out/`
    # keeps the source basename, i.e. the *store* name (<hash>-basalt-uv.lock),
    # and basalt checks for these beside the binary under their real names.
    cp ${published /opt/basalt/current/VERSION} $out/VERSION
    cp ${published /opt/basalt/current/pyproject.toml} $out/pyproject.toml
    cp ${published /opt/basalt/current/uv.lock} $out/uv.lock
    cp ${published /opt/basalt/current/LICENSE} $out/LICENSE
    cp ${published /opt/basalt/current/THIRD_PARTY_LICENSES} $out/THIRD_PARTY_LICENSES
    chmod -R u+w "$out"
  '';
in
{
  # Dedicated service account instead of an interactive user: a compromised
  # inference server no longer inherits ~/. (ssh keys, secrets, dotfiles).
  users.groups.basalt = { };
  users.users.basalt = {
    isSystemUser = true;
    group = "basalt";
    # basalt writes caches under $HOME/.cache; the default system-user home
    # (/var/empty) is read-only under ProtectSystem=strict.
    home = "/srv/basalt";
  };

  # Models + service state live outside /home so ProtectHome=strict works.
  # The service may write directly under /srv/basalt; the models dir is
  # root-owned, so it is read-only to the service.
  systemd.tmpfiles.rules = [
    "d /srv/basalt 0775 root basalt -"
    "d /srv/basalt/models 0755 root root -"
  ];

  # Local basalt inference server (serves the console UI on the API port)
  systemd.services.basalt = {
    enable = true;
    description = "Basalt";
    # Start after network is up (use "multi-user.target" if it doesn't need network)
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];

    # nix-ld's loader settings land in /etc/environment, which login shells
    # read but services should not depend on; pin them on the unit instead.
    environment.NIX_LD_LIBRARY_PATH =
      "/run/current-system/sw/lib:"
      + lib.makeLibraryPath config.programs.nix-ld.libraries;

    # If basalt's ELF interpreter is the store glibc instead of nix-ld's
    # loader, dlopen("libnvidia-ml.so.1") ignores NIX_LD_LIBRARY_PATH and
    # only honors LD_LIBRARY_PATH/RPATH — which is how the old nix-shell
    # invocation made the driver visible. LD_LIBRARY_PATH works for both
    # loader kinds, so set it too. /run/opengl-driver/lib is the system's
    # live driver lib dir (hardware.graphics); the explicit package is the
    # version-matched belt-and-braces.
    environment.LD_LIBRARY_PATH =
      "${lib.getLib config.hardware.nvidia.package}/lib:/run/opengl-driver/lib";

#        --gpu-share 1,1 \
#  --gpu-mode peer \
#  --ple-io ram \

    serviceConfig = {
      # NOTE: host allowlist — console is browsed by hostname and the peer
      # host's litellm connects as nixosai:3001 too. If you ever browse via
      # mDNS (nixosai.local) or by IP, add matching --allowed-host entries.
      # This is a host-confusion guard, not access control (the Host header
      # is trivially spoofable); the firewall + lanCidr are the boundary.
      # Flag syntax assumed repeatable (llama.cpp-style); confirm with
      # `basalt serve --help | grep -i allowed-host`.
      ExecStart = ''
        ${basalt}/bin/basalt serve \
        --model /srv/basalt/models/Qwen3.8-FN-NVFP4-DQ6_K.basalt \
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
        --port 3001 \
        --allowed-host nixosai --allowed-host nixosai:3001 \
        --allowed-host localhost --allowed-host localhost:3001 \
        --allowed-host 127.0.0.1 --allowed-host 127.0.0.1:3001 \
      '';

      User = "basalt";
      Group = "basalt";

      # Automatically restart if the program crashes, but fail the unit if
      # it crash-loops against a wedged GPU instead of spinning forever.
      Restart = "always";
      RestartSec = "5s";

      WorkingDirectory = "/srv/basalt";

      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      ProtectHome = "strict";
      ProtectKernelTunables = true;
      ProtectKernelModules = true;
      ProtectControlGroups = true;
      LockPersonality = true;
      RestrictSUIDSGID = true;
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" "AF_NETLINK" ];
      RestrictNamespaces = true;
      ReadWritePaths = [ "/srv/basalt" ];

      # Tighter options — enable one at a time; each has a plausible runtime
      # conflict. Watch `journalctl -u basalt` for EPERM between attempts.
      # RestrictRealtime = true;  # breaks if basalt sets RT scheduling for CPU prefill
      # SystemCallFilter = [ "@system-service" "@io-ctl" ];  # verify GPU ioctl access
      # MemoryDenyWriteExecute = true;  # breaks if basalt JITs
    };

    unitConfig = {
      StartLimitIntervalSec = "5min";
      StartLimitBurst = 10;
    };
  };

  # Basalt console + API: LAN only (covers console browsing and the peer
  # host's litellm). Ports must stay in sync with --port above.
  networking.firewall.extraCommands = ''
    iptables -A nixos-fw -p tcp -s ${config.llm.lanCidr} --dport 3001 -j nixos-fw-accept
  '';

  # enable huge pages and prevent swap thrashing
  boot.kernelParams = [
    "transparent_hugepage=always" # enable huge pages for better AVX512 support with basalt
    "vm.swappiness=1" # discourage swapping applications to swap
    "pcie_aspm=off"  # turn off power management on GPU
  ];

  # The basalt binary is an unpatched build: nix-ld provides the dynamic
  # loader and these libraries system-wide (mirrors what the old shell.nix
  # supplied via nix-shell). The nvidia package provides libcuda.so.1 and
  # libnvidia-ml.so.1 (NVML); pinning hardware.nvidia.package keeps the
  # userspace driver version-matched to the loaded kernel module.
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [
    stdenv.cc.cc.lib
    zlib
  ] ++ [
    config.hardware.nvidia.package
  ];
}
