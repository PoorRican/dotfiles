# Shared shape for the cbox desktop daemons (nix/modules/hyprland-desktop.nix,
# nix/modules/cbox-shell.nix): `desktopService description exec`.
#
# Each one owns a single long-lived process; the user manager respawns it on
# death. StartLimit* keeps a flapping applet from tight-looping on the GPU after
# a wedged reset; both StartLimit keys live in [Unit], not [Service] (systemd
# rejects them there with "Unknown key 'StartLimitIntervalSec' in section
# [Service]", leaving the daemons with no rate limit at all).
#
# The daemons belong to graphical-session.target, which nothing activates in the
# cbox console-login session. The lingering user manager therefore leaves them
# alone at boot, before any compositor exists; the Hyprland start and reload
# hooks (configs/hypr/hyprland.lua) start them once Wayland is ready.
#
# The description is an argument rather than an `// { Unit.Description = }`
# override: `//` replaces the whole Unit attrset, which would drop PartOf and the
# StartLimit keys. Extend the result with lib.recursiveUpdate.
description: exec: {
  Unit = {
    Description = description;
    After = [ "graphical-session.target" ];
    PartOf = [ "graphical-session.target" ];
    StartLimitIntervalSec = 30;
    StartLimitBurst = 5;
  };
  Service = {
    ExecStart = exec;
    Restart = "always";
    RestartSec = 3;
  };
  Install.WantedBy = [ "graphical-session.target" ];
}
