# cbox Quickshell desktop shell (configs/quickshell/cbox): the top bar with its
# drop-down panels, and the left side panel with the Hermes agent tabs and the
# notes tab, the window switcher and overview, and the notification daemon. It is
# the whole desktop shell of the Hyprland session.
#
# `my.cboxShell.package` is ONE derivation holding the complete runnable shell
# directory: the QML sources plus generated/ (themes.json, the palettes of every
# configs/desktop-themes/*.nix plus the theme `my.desktop.theme` selects, and the
# .qsb shaders compiled from crt/shaders/*.frag).
# The module links it to ~/.config/quickshell/cbox and runs `quickshell -c cbox`
# as a user service, using Quickshell from the running OS. On Arch this
# remains the pacman binary so it uses the native graphics stack.
#
# Build it without a switch:
#   nix build .#homeConfigurations.cbox.config.my.cboxShell.package
# bin/cbox-shell-dev copies its generated/ into the worktree for live reload.
{ config, lib, pkgs, dotfiles, ... }:
let
  cfg = config.my.cboxShell;
  desktopService = import ../lib/desktop-service.nix;

  homeDir = config.home.homeDirectory;
  hmBin = homeDir + "/.local/state/nix/profiles/home-manager/home-path/bin";
  nixBin = "/nix/var/nix/profiles/default/bin";

  startShell = pkgs.writeShellScript "start-cbox-shell" ''
    if test -x /run/current-system/sw/bin/systemctl; then
      export PATH="${hmBin}:/run/wrappers/bin:/run/current-system/sw/bin:$PATH"
      exec /run/current-system/sw/bin/quickshell -c cbox
    fi
    exec /usr/bin/quickshell -c cbox
  '';

  waylandRoundtrip = pkgs.runCommandCC "cbox-wayland-roundtrip" {
    nativeBuildInputs = [ pkgs.pkg-config ];
    buildInputs = [ pkgs.wayland ];
  } ''
    cat > check.c <<'EOF'
    #include <wayland-client.h>

    int main(void) {
      struct wl_display *display = wl_display_connect(NULL);
      if (!display)
        return 1;
      const int ready = wl_display_roundtrip(display) >= 0;
      wl_display_disconnect(display);
      return !ready;
    }
    EOF
    $CC -o "$out" check.c $(pkg-config --cflags --libs wayland-client)
  '';

  # A socket can exist before Hyprland dispatches Wayland requests. Require a
  # client round trip, bounded in case the compositor is no longer responding.
  waylandReady = pkgs.writeShellScript "cbox-wayland-ready" ''
    test -n "$WAYLAND_DISPLAY" && test -n "$HYPRLAND_INSTANCE_SIGNATURE" || exit 1
    # ExecCondition treats exit 255 as a unit failure, not a skipped start.
    ${pkgs.coreutils}/bin/timeout 8s ${waylandRoundtrip} || exit 1
  '';

  src = dotfiles + "/configs/quickshell/cbox";

  # Every desktop theme, so the shell can switch between them at run time
  # (Settings key `theme`). Same palette files every other desktop app renders
  # its colours from; `default` is the theme `my.desktop.theme` selects, which
  # the shell uses until the user picks another one.
  themeDir = dotfiles + "/configs/desktop-themes";
  themeNames = lib.sort lib.lessThan (lib.concatMap
    (file: lib.optional (lib.hasSuffix ".nix" file) (lib.removeSuffix ".nix" file))
    (builtins.attrNames (builtins.readDir themeDir)));
  themes = lib.genAttrs themeNames (name:
    lib.mapAttrs (_: hex: "#${hex}") (import (themeDir + "/${name}.nix")));
  defaultTheme = config.my.desktop.theme;
  themeCatalog = pkgs.writeText "cbox-shell-themes.json" (builtins.toJSON {
    default = defaultTheme;
    inherit themes;
  });

  # The three families of the Lacquer look that the pacman Quickshell cannot
  # find on its own (JetBrainsMono Nerd Font comes from hyprland-desktop.nix):
  # Poiret One (clock and display numerals), Josefin Sans (tracked capitals) and
  # Jost (reading text and values). google-fonts installs only the named
  # families, as the variable fonts of the upstream repository; Qt reads their
  # named instances through fontconfig (deco/README.md lists the weights used).
  # `fonts.fontconfig.enable` puts the Home Manager profile's share/fonts on
  # the fontconfig path of every program started from the session.
  shellFonts = pkgs.google-fonts.override {
    fonts = [ "Poiret One" "Josefin Sans" "Jost" ];
  };

  shellDir = pkgs.runCommand "cbox-quickshell" {
    # qsb: Qt 6 ShaderEffect needs shaders pre-compiled to .qsb, and the host has no qsb.
    nativeBuildInputs = [ pkgs.qt6.qtshadertools ];
  } ''
    mkdir -p "$out"
    cp -r ${src}/. "$out"/
    chmod -R u+w "$out"

    # generated/ is ours alone; never carry over a dev-filled copy from the source tree.
    rm -rf "$out/generated"
    mkdir -p "$out/generated/shaders"
    cp ${themeCatalog} "$out/generated/themes.json"

    for shader in ${src}/crt/shaders/*.frag; do
      qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 \
        -o "$out/generated/shaders/$(basename "$shader").qsb" "$shader"
    done
  '';
in
{
  imports = [ ./desktop-theme.nix ];

  options.my.cboxShell.package = lib.mkOption {
    type = lib.types.package;
    readOnly = true;
    description = "Complete runnable cbox Quickshell directory: sources plus generated/ (theme palettes, compiled shaders).";
  };

  options.my.cboxShell.fonts = lib.mkOption {
    type = lib.types.package;
    readOnly = true;
    description = "Poiret One, Josefin Sans and Jost, the families the shell's type roles (deco/README.md) name; installed into the profile so fontconfig finds them.";
  };

  config = {
    assertions = [{
      assertion = themes ? ${defaultTheme};
      message = "my.desktop.theme = ${defaultTheme} has no configs/desktop-themes/${defaultTheme}.nix for the cbox shell";
    }];

    my.cboxShell.package = shellDir;
    my.cboxShell.fonts = shellFonts;

    fonts.fontconfig.enable = true;
    home.packages = [ cfg.fonts ];

    xdg.configFile."quickshell/cbox".source = cfg.package;

    home.file.".local/bin/cbox-wayland-ready".source = waylandReady;

    # The Hyprland hook starts the shell after publishing the ready session.
    # Do not also pull it in at default.target, before the compositor exists.
    systemd.user.services.hypr-cbox-shell = lib.recursiveUpdate
      (removeAttrs (desktopService "cbox desktop shell (quickshell bar and side panel)" "${startShell}") [ "Install" ])
      {
        # The config is a store path baked into the symlink, so a changed shell
        # must restart the service; Quickshell's own live reload cannot see it.
        Unit.X-Restart-Triggers = [ "${cfg.package}" ];
        Unit.ConditionEnvironment = "WAYLAND_DISPLAY";
        # Notification D-Bus activation can request the unit independently.
        Service.ExecCondition = "${waylandReady}";
        Service.Environment = [
          "PATH=${hmBin}:${nixBin}:/usr/local/bin:/usr/bin:/bin"
          "QT_QPA_PLATFORM=wayland"
        ];
      };

    # The portal can also be activated early by clients unrelated to the shell.
    # Skip the launch before executing the backend; systemd need not retry it.
    xdg.configFile."systemd/user/xdg-desktop-portal-hyprland.service.d/wayland-ready.conf".text = ''
      [Unit]
      ConditionEnvironment=HYPRLAND_INSTANCE_SIGNATURE

      [Service]
      ExecCondition=${waylandReady}
    '';

    # Start the shell for notifications even if it is not already running.
    # This user-level activation file takes priority over the packaged dunst
    # activation file (dunst itself is still used by the i3 session).
    xdg.dataFile."dbus-1/services/org.freedesktop.Notifications.service".text = ''
      [D-BUS Service]
      Name=org.freedesktop.Notifications
      Exec=${pkgs.coreutils}/bin/false
      SystemdService=hypr-cbox-shell.service
    '';
  };
}
