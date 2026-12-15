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
      # 5090
      profiles.Overclocked.gpus."10DE:2B85-10DE:2057-0000:01:00.0" =
      {
        power_mizer_mode = "PreferMaximumPerformance";
        power_cap = 575;
        min_core_clock = 210;
        max_core_clock = 3000;
        gpu_clock_offsets."0" = 350;
        mem_clock_offsets."0" = 5500;
      };
      profiles.Overclocked.gpus."10DE:2B85-10DE:2057-0000:03:00.0" =
      {
        power_mizer_mode = "PreferMaximumPerformance";
        power_cap = 575;
        min_core_clock = 210;
        max_core_clock = 3000;
        gpu_clock_offsets."0" = 350;
        mem_clock_offsets."0" = 5500;
      };

      current_profile = "Overclocked";
    };
  };

  # Strip quotes from numeric p-state keys ('0': -> 0:) when NixOS copies settings to /etc/lact/config.yaml
  systemd.services.lactd.preStart = lib.mkAfter ''
    ${pkgs.gnused}/bin/sed -i -E "s/^([[:space:]]*)'([0-9]+)':/\1\2:/g" /etc/lact/config.yaml
  '';

}
