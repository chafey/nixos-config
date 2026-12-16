# modules/base-packages.nix
{ pkgs, ... }: {

  environment.variables.EDITOR = "vim";

  environment.systemPackages = with pkgs; [
    ((vim-full.override { }).customize {
      name = "vim";
      vimrcConfig.customRC = ''
        syntax on
        filetype plugin indent on

        set expandtab
        set tabstop=2
        set shiftwidth=2
        set softtabstop=2
        set smarttab
        set autoindent
      '';
    })
    wget
    curl
    btop
    fastfetch
    pciutils
  ];
}
