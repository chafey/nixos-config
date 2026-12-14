# modules/vnme.nix
{ pkgs, ... }: {
  # log to ram to minimize ssd writing
    services.journald.settings.Journal = {
      Storage = "volatile";
      RuntimeMaxUse = "100M";
    };

     # use none schedule for nvme drive to improve speed
    services.udev.extraRules = ''
      ACTION=="add|change", KERNEL=="nvme[0-9]*n[0-9]*p[0-9]*", ATTR{queue/scheduler}="none"
      KERNEL=="uinput", MODE="0660", GROUP="input", SYMLINK+="uinput"
    '';
}
