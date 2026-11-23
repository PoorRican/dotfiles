# i3 desktop environment bits for cbox.
{ config, dotfiles, lib, pkgs, ... }:
let
  polybarWithI3 = pkgs.polybar.override {
    i3Support = true;
    pulseSupport = true;
  };

  p = config.my.desktop.palette;

  # dunst's INI dialect: strings are quoted, numbers are bare.
  toDunstIni = lib.generators.toINI {
    mkKeyValue = key: value:
      "${key}=${if lib.isString value then ''"${value}"'' else toString value}";
  };
in
{
  # Shares the cbox desktop theme (rofi and dunst colours) with the Hyprland session.
  imports = [ ./desktop-theme.nix ];

  fonts.fontconfig.enable = true;

  home.packages = with pkgs; [
    i3
    i3lock-color
    betterlockscreen
    xss-lock
    imagemagick
    alacritty
    # rofi comes from pacman; see the note in hyprland-desktop.nix.
    rofi-emoji
    clipmenu
    dunst
    libnotify
    pavucontrol
    networkmanagerapplet
    snixembed
    picom
    xkill
    xclip
    xdotool
    xinput
    jq
    bluez
    blueman
    feh
    font-awesome
    nerd-fonts.jetbrains-mono
  ];

  # dunst is the i3 session's notification daemon; configs/i3/config starts it.
  # `services.dunst` is not used: its user service is how dunst used to run in
  # the Hyprland session, where the cbox shell now owns
  # org.freedesktop.Notifications (nix/modules/cbox-shell.nix).
  # Styled from `my.desktop.palette`: square frame in the accent colour, dimmed
  # low urgency, urgent-colour frame for critical.
  xdg.configFile."dunst/dunstrc".text = toDunstIni {
    global = {
      font = "JetBrainsMono Nerd Font 11";
      origin = "top-right";
      # Clear the bar strip plus the outer gap.
      offset = "(20, 53)";
      width = 380;
      height = "(0, 240)";
      notification_limit = 5;
      padding = 10;
      horizontal_padding = 12;
      text_icon_padding = 10;
      gap_size = 6;
      frame_width = 2;
      corner_radius = 0;
      separator_color = "frame";
      markup = "full";
      format = "<b>%s</b>\\n%b";
      alignment = "left";
      ellipsize = "end";
      icon_position = "left";
      max_icon_size = 32;
      progress_bar_frame_width = 1;
      progress_bar_corner_radius = 0;
      highlight = "#${p.accent}";
    };
    urgency_low = {
      background = "#${p.bg}";
      foreground = "#${p.muted}";
      frame_color = "#${p.edge}";
      timeout = 5;
    };
    urgency_normal = {
      background = "#${p.bg}";
      foreground = "#${p.fg}";
      frame_color = "#${p.accent}";
      timeout = 8;
    };
    urgency_critical = {
      background = "#${p.bg}";
      foreground = "#${p.fg}";
      frame_color = "#${p.urgent}";
      highlight = "#${p.urgent}";
      timeout = 0;
    };
  };

  xdg.configFile."i3/config".source = dotfiles + "/configs/i3/config";
  xdg.configFile."rofi/config.rasi".source = dotfiles + "/configs/rofi/config.rasi";
  xdg.configFile."rofi/symbols.tsv".source = dotfiles + "/configs/rofi/symbols.tsv";

  home.file.".local/bin/i3-natural-scroll" = {
    source = dotfiles + "/bin/i3-natural-scroll";
    executable = true;
  };
  home.file.".local/bin/i3-start-clipmenud" = {
    source = dotfiles + "/bin/i3-start-clipmenud";
    executable = true;
  };
  home.file.".local/bin/i3-clipboard-menu" = {
    source = dotfiles + "/bin/i3-clipboard-menu";
    executable = true;
  };
  home.file.".local/bin/i3-symbol-picker" = {
    source = dotfiles + "/bin/i3-symbol-picker";
    executable = true;
  };
  home.file.".local/bin/i3-keybindings-menu" = {
    source = dotfiles + "/bin/i3-keybindings-menu";
    executable = true;
  };
  home.file.".local/bin/i3-lock" = {
    source = dotfiles + "/bin/i3-lock";
    executable = true;
  };
  home.file.".local/bin/i3-vivaldi" = {
    source = dotfiles + "/bin/i3-vivaldi";
    executable = true;
  };
  home.file.".local/bin/i3-quake-terminal" = {
    source = dotfiles + "/bin/i3-quake-terminal";
    executable = true;
  };
  home.file.".local/bin/i3-toolbox" = {
    source = dotfiles + "/bin/i3-toolbox";
    executable = true;
  };
  home.file.".local/bin/i3-toolbox-autohide" = {
    source = dotfiles + "/bin/i3-toolbox-autohide";
    executable = true;
  };
  home.file.".local/bin/i3-bluetooth-keyboard" = {
    source = dotfiles + "/bin/i3-bluetooth-keyboard";
    executable = true;
  };
  home.file.".local/bin/polybar-bluetooth" = {
    source = dotfiles + "/bin/polybar-bluetooth";
    executable = true;
  };

  services.polybar = {
    enable = true;
    package = polybarWithI3;
    config = dotfiles + "/configs/polybar/config.ini";
    script = "polybar main &";
  };
}
