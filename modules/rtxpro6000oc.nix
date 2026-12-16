# modules/rtxpro6000oc.nix
{ pkgs, lib, ... }: {
  services.lact = {
    enable = true;
    settings = {
      version = 5;
      daemon = {
        log_level = "info";
        admin_group = "wheel";
        disable_clocks_cleanup = false;
      };
      apply_settings_timer = 5;
      gpus."10DE:2BB4-10DE:204C-0000:c1:00.0" =
      {
        #mem_clock_offsets."0" = 0;
        power_cap = 300.0; # Must be a float within 250.0 - 325.0
      };
      # RTX Pro 6000 MaxQ Slot 1 (GPU 1)
      profiles.Overclocked.gpus."10DE:2BB4-10DE:204C-0000:f1:00.0" =
      {
        #power_mizer_mode = "PreferMaximumPerformance";
        power_mizer_mode = "Adaptive";
        power_cap = 325;
        min_core_clock = 210;
        max_core_clock = 2300;
        gpu_clock_offsets."0" = 300;
        mem_clock_offsets."0" = 2700;
      };
      # RTX Pro 6000 MaxQ Slot 4 (GPU 0)
      profiles.Overclocked.gpus."10DE:2BB4-10DE:204C-0000:c1:00.0" =
      {
        power_mizer_mode = "Adaptive";
        power_cap = 325;
        min_core_clock = 210;
        max_core_clock = 2300;
        gpu_clock_offsets."0" = 300;
        mem_clock_offsets."0" = 2700;
      };


      current_profile = "Overclocked";
    };
  };

  # Strip quotes from numeric p-state keys ('0': -> 0:) when NixOS copies settings to /etc/lact/config.yaml
  systemd.services.lactd.preStart = lib.mkAfter ''
    ${pkgs.gnused}/bin/sed -i -E "s/^([[:space:]]*)'([0-9]+)':/\1\2:/g" /etc/lact/config.yaml
  '';

}
