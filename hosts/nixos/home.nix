{ config, pkgs, ... }:

{
  home.username = "home";
  home.homeDirectory = "/home/home";
  # Leave stateVersion alone. It is auto generated and determines
  # file structure format.
  home.stateVersion = "24.11";

  # Shared Modules
  imports = [
    ./../../modules/nixos/firefox.nix
    ./../../modules/nixos/git.nix
    ./../../modules/common/neovim.nix
    ./../../modules/common/shell.nix
    ./../../modules/common/vscode.nix
    ./../../modules/common/wezterm.nix
  ];

  home.sessionVariables = {
    # `vim` is neovim here via vimAlias in modules/common/neovim.nix. Set
    # explicitly because that module's defaultEditor is off — see the comment
    # there for why.
    EDITOR = "vim";
    VISUAL = "vim";
    BROWSER = "firefox";
    SOPS_AGE_KEY_FILE = "${config.home.homeDirectory}/.config/sops/age/keys.txt";
    MOZ_ENABLE_WAYLAND = "1";
  };

  home.packages = with pkgs; [
    age
    claude-code
    direnv
    nix-direnv
    gcc
    godot_4
    iptables
    libreoffice
    lsof
    mpv
    signal-desktop
    sops
    tcpdump
    transmission_4-qt
    vlc
    wl-clipboard
    yt-dlp
  ];

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  # Disable Gnome donation reminder
  dconf.settings = {
    "org/gnome/settings-daemon/plugins/housekeeping" = {
      donation-reminder-enabled = false;
    };
  };

  home.shellAliases = {
    fix-mule = "sudo umount -l /drives/mule && sudo ntfsfix -d /dev/disk/by-uuid/F81EE57C1EE533F2";
    rebuild = "nixos-rebuild switch --flake ~/nixos-config/#nixos --sudo";
    cleanup = "sudo nix-collect-garbage -d";
    sunvim = "sudo -E nvim";
    pbcopy = "wl-copy";
    pbpaste = "wl-paste";
  };

  programs.readline = {
    enable = true;
    extraConfig = ''
      # Disable the weird characters during paste
      set enable-bracketed-paste off
      # Readline is how bash terminal handles
      # character inputs
    '';
  };

  programs.home-manager.enable = true;
}
