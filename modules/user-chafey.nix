# modules/user-chafey.nix
{ pkgs, ... }: {
  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users."chafey" = {
    isNormalUser = true;
    description = "Chris Hafey";
    extraGroups = [ "networkmanager" "wheel" "docker"];
    packages = with pkgs; [
    #  thunderbird
    ];
  };

  programs.git = {
    enable = true;
    config = {
      user = {
        name = "Chris Hafey";
        email = "chafey@gmail.com";
      };
      init.defaultBranch = "main";
      safe.directory = "/etc/nixos";
    };
  };

}
