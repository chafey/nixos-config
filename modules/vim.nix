# modules/vim.nix
{ pkgs, ... }: {
  environment.variables.EDITOR = "vim";

  environment.systemPackages = with pkgs; [
    ((vim-full.override { }).customize {
      name = "vim";
      vimrcConfig.customRC = ''
        set nocompatible
        syntax on
        filetype plugin indent on

        set encoding=utf-8
        set backspace=indent,eol,start
        set expandtab
        set tabstop=2
        set shiftwidth=2
        set softtabstop=2
        set smarttab
        set autoindent

        set incsearch
        set ignorecase
        set smartcase
        set wildmenu
        set ruler
        set laststatus=2
        set nomodeline

        augroup vim_filetype_overrides
          autocmd!
          autocmd FileType python setlocal expandtab tabstop=4 shiftwidth=4 softtabstop=4
          autocmd FileType go setlocal noexpandtab tabstop=4 shiftwidth=4 softtabstop=4
          autocmd FileType nix,yaml,markdown setlocal expandtab tabstop=2 shiftwidth=2 softtabstop=2
          autocmd FileType markdown setlocal wrap linebreak
        augroup END
      '';
    })
  ];
}
