# Hyprland desktop environment bits for cbox.
# The OS-level console login and launcher are installed by
# bin/cbox-switch-to-hyprland-os; Home Manager owns user config and tools.
{ config, dotfiles, lib, pkgs, ... }:
{
  imports = [ ./desktop-theme.nix ];

  fonts.fontconfig.enable = true;

  # rofi itself comes from pacman (bin/cbox-switch-to-hyprland-os): the
  # nixpkgs build links an older fontconfig that cannot parse Arch's
  # /etc/fonts/conf.d and prints a page of warnings on every launch.
  # rofi-emoji stays for its emoji database (rofi-emoji/all_emojis.txt).
  home.packages = with pkgs; [
    rofi-emoji
    wl-clipboard
    cliphist
    wtype
    libnotify
    pavucontrol
    networkmanagerapplet
    bluez
    blueman
    lxqt.lxqt-policykit
    jq
    font-awesome
    nerd-fonts.jetbrains-mono
  ];

  # Desktop daemons that must survive a Hyprland crash/respawn. Hyprland's
  # `hyprland.start` hook fires only on a fresh compositor process start, so it
  # cannot run when the start-hyprland watchdog respawns Hyprland in safe mode
  # or when "Load config" reloads. Running these as systemd user services with
  # Restart=always means the (still-alive) user manager respawns them whenever
  # they die. They are enabled on default.target because LightDM does not
  # activate graphical-session.target for this session.
  # The Hyprland Lua config still `systemctl --user start`s these at
  # hyprland.start and on `config.reloaded` so the environment is current and
  # they are up even before their default.target enablement has taken effect.
  systemd.user.services = let
    homeDir = config.home.homeDirectory;
    hmBin = homeDir + "/.local/state/nix/profiles/home-manager/home-path/bin";

    # Shared shape for the cbox desktop daemons: see ../lib/desktop-service.nix.
    desktopService = import ../lib/desktop-service.nix;
  in {
    # Reapplies the cbox grave-key runtime binds (see bin/pk-wiki --watch-binds).
    # Targets graphical-session.target like before; started explicitly from the
    # Hyprland autostart hook because LightDM does not activate that target.
    hypr-runtime-binds = {
      Unit = {
        Description = "Reapply cbox Hyprland runtime key bindings";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "${homeDir}/.local/bin/pk-wiki --watch-binds";
        Restart = "always";
        RestartSec = 2;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    hypr-blueman-applet =
      desktopService "cbox Bluetooth applet (blueman-applet)"
      (hmBin + "/blueman-applet");

    hypr-lxqt-policykit-agent =
      desktopService "cbox Wayland Polkit agent (lxqt-policykit-agent)"
      (hmBin + "/lxqt-policykit-agent");

    hypr-nm-applet =
      desktopService "cbox NetworkManager applet (nm-applet)"
      (hmBin + "/nm-applet");

    # Native Wayland clipboard history. Two long-lived watch processes
    # (text + image) instead of the previous one-shot hypr-start-cliphist.
    hypr-cliphist-text =
      desktopService "cbox Wayland clipboard history watcher (text)"
      "${hmBin}/wl-paste --type text --watch cliphist store";

    hypr-cliphist-image =
      desktopService "cbox Wayland clipboard history watcher (image)"
      "${hmBin}/wl-paste --type image --watch cliphist store";

    # Idle-time lock + DPMS. bin/hypr-idle resolves the live Wayland display
    # from the Hyprland process before exec'ing hypridle with
    # ~/.config/hypr/hypridle.conf, or with the timer override the cbox shell's
    # display settings write to $XDG_STATE_HOME/cbox-shell/hypridle.conf when
    # that file has listener rules. The hyprlock binary it triggers is the
    # system (pacman) build, not the Nix one: the Nix-store build ABRTed on
    # EGL_EXT_platform_base on cbox in Aug 2026.
    hypr-idle =
      desktopService "cbox Hyprland idle lock + DPMS (hypridle)"
      "${homeDir}/.local/bin/hypr-idle";
  };

  home.sessionVariables = {
    BROWSER = "vivaldi-stable";
    NIXOS_OZONE_WL = "1";
    ELECTRON_OZONE_PLATFORM_HINT = "auto";
    MOZ_ENABLE_WAYLAND = "1";
  };

  xdg.configFile."hypr/hyprland.lua" = {
    source = dotfiles + "/configs/hypr/hyprland.lua";
    force = true;
  };
  xdg.configFile."hypr/window-controls.lua".source =
    dotfiles + "/configs/hypr/window-controls.lua";
  # Lock screen + idle handling. PAM must be installed separately via
  # bin/cbox-setup-hyprlock-pam (needs root); without it hyprlock falls back
  # to /etc/pam.d/su -> pam_rootok.so and rejects every non-root password.
  xdg.configFile."hypr/hyprlock.conf" = {
    source = dotfiles + "/configs/hypr/hyprlock.conf";
    force = true;
  };
  xdg.configFile."hypr/hypridle.conf" = {
    source = dotfiles + "/configs/hypr/hypridle.conf";
    force = true;
  };
  xdg.configFile."rofi/config.rasi".source = lib.mkDefault (dotfiles + "/configs/rofi/config.rasi");
  xdg.configFile."rofi/symbols.tsv".source = lib.mkDefault (dotfiles + "/configs/rofi/symbols.tsv");
  xdg.configFile."rofi/prose-symbols.tsv".source = lib.mkDefault (dotfiles + "/configs/rofi/prose-symbols.tsv");

  # Ghostty is the Hyprland terminal; it replaces the hand-written local config.
  xdg.configFile."ghostty/config" = {
    source = dotfiles + "/configs/ghostty/hyprland-config";
    force = true;
  };

  # Never deploy the profile without a startup lock into a LightDM session
  # that can still autologin. Run before any generation links are changed.
  home.activation.requireCboxConsoleLogin = lib.hm.dag.entryBefore [ "checkLinkTargets" ] ''
    lightdm_legacy=/etc/lightdm/lightdm.conf.d/50-cbox-hyprland.conf
    if [[ -e "$lightdm_legacy" || -L "$lightdm_legacy" ]] ||
      ! lightdm_state=$(/usr/bin/systemctl show -p ActiveState -p UnitFileState lightdm.service) ||
      ! grep -Fxq 'ActiveState=inactive' <<<"$lightdm_state" ||
      ! grep -Eq '^UnitFileState=(disabled|masked)?$' <<<"$lightdm_state"; then
      echo "cbox: run sudo ./bin/cbox-switch-to-hyprland-os, reboot, and activate from tty2 before removing the startup lock." >&2
      exit 1
    fi
  '';

  # Start Hyprland only on an interactive login to tty1.
  home.file.".zprofile" = {
    source = dotfiles + "/configs/zsh/cbox-zprofile";
    force = true;
  };

  home.file.".local/bin/cbox-switch-to-hyprland-os" = {
    source = dotfiles + "/bin/cbox-switch-to-hyprland-os";
    executable = true;
  };
  home.file.".local/bin/hypr-start-cliphist" = {
    source = dotfiles + "/bin/hypr-start-cliphist";
    executable = true;
  };
  home.file.".local/bin/hypr-clipboard-menu" = {
    source = dotfiles + "/bin/hypr-clipboard-menu";
    executable = true;
  };
  home.file.".local/bin/hypr-symbol-picker" = {
    source = dotfiles + "/bin/hypr-symbol-picker";
    executable = true;
  };
  home.file.".local/bin/hypr-prose-symbol-picker" = {
    source = dotfiles + "/bin/hypr-prose-symbol-picker";
    executable = true;
  };
  home.file.".local/bin/hypr-keybindings-menu" = {
    source = dotfiles + "/bin/hypr-keybindings-menu";
    executable = true;
  };
  # The bar's Drift item runs this once a second (configs/quickshell/cbox/bar/items/DriftItem.qml).
  home.file.".local/bin/drift-status" = {
    source = pkgs.writeShellScript "drift-status" ''
      exec ${pkgs.python313}/bin/python3 ${dotfiles + "/bin/drift-status"} "$@"
    '';
    executable = true;
  };
  home.file.".local/bin/sysadmin" = {
    source = dotfiles + "/bin/sysadmin";
    executable = true;
  };
  home.file.".local/bin/pk-wiki" = {
    source = dotfiles + "/bin/pk-wiki";
    executable = true;
  };
  home.file.".local/bin/cbox-setup-hyprlock-pam" = {
    source = dotfiles + "/bin/cbox-setup-hyprlock-pam";
    executable = true;
  };
  home.file.".local/bin/hypr-idle" = {
    source = dotfiles + "/bin/hypr-idle";
    executable = true;
  };

  xdg.dataFile."applications/project-kairos-wiki.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Project Kairos Wiki
    GenericName=Wiki workspace
    Comment=Open the Project Kairos wiki Zellij session
    Exec=${config.home.homeDirectory}/.local/bin/pk-wiki --show
    Terminal=false
    Categories=Utility;
    StartupWMClass=com.projectkairos.wiki
    Keywords=Kairos;Wiki;Zellij;Neovim;pi;
  '';

  xdg.dataFile."applications/cbox-sysadmin.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=cbox Sysadmin
    GenericName=Sysadmin workspace
    Comment=Open the sysadmin Zellij session
    Exec=${config.home.homeDirectory}/.local/bin/sysadmin --show
    Terminal=false
    Categories=Utility;
    StartupWMClass=com.cbox.sysadmin
    Keywords=Sysadmin;Hermes;Zellij;Terminal;
  '';

  xdg.configFile."mimeapps.list" = {
    force = true;
    text = ''
      [Default Applications]
      text/html=vivaldi-stable.desktop
      x-scheme-handler/http=vivaldi-stable.desktop
      x-scheme-handler/https=vivaldi-stable.desktop
      x-scheme-handler/about=vivaldi-stable.desktop
      x-scheme-handler/unknown=vivaldi-stable.desktop

      [Added Associations]
      text/html=vivaldi-stable.desktop;
      x-scheme-handler/http=vivaldi-stable.desktop;
      x-scheme-handler/https=vivaldi-stable.desktop;
    '';
  };
}
