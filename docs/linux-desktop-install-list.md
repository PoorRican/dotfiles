# Linux desktop install list

Working backlog for packages/services to install or enable while bringing up the Linux i3 desktop.

## Current discovery notes

- Bluetooth hardware is present as `hci0` and is not rfkill-blocked.
- `i3` and `i3bar` are present on the live system.
- `polybar`, `bluetoothctl`, `blueman-manager`, and `blueman-applet` are not currently in `PATH` on the live system.
- The dotfiles repo already has a Polybar config at `configs/polybar/config.ini` and enables Polybar from `nix/modules/i3-desktop.nix`.

## Install / enable backlog

### Bluetooth base stack

Needed so the existing Bluetooth adapter can actually be managed from userspace.

- Nix/Home Manager package candidates: `bluez`, `bluez-tools`, `blueman`
- Arch package candidates: `bluez`, `bluez-utils`, `blueman`
- System service needed on non-NixOS Arch-style installs: `bluetooth.service`
  - Example manual enablement: `sudo systemctl enable --now bluetooth.service`

Notes:

- Home Manager can put Bluetooth tools like `bluetoothctl`/Blueman on `PATH`, but the Bluetooth daemon/service is system-level.
- If this machine becomes NixOS later, the equivalent system setting is likely `hardware.bluetooth.enable = true;` plus any desktop/tray packages.

### Desktop background / wallpaper

Preferred first pass for X11+i3: **`feh`**.

Why:

- Very lightweight and common in i3 setups.
- Works well with a simple i3 autostart line.
- Can restore a background from a generated `~/.fehbg` script.
- Avoids a heavier GUI/background daemon unless we decide we want wallpaper browsing/rotation.

Backlog items:

- Install `feh`.
- Add a wallpaper directory, likely under the dotfiles repo or `~/Pictures/wallpapers`.
- Add an i3 startup line such as:
  - `exec_always --no-startup-id feh --bg-fill /path/to/wallpaper.jpg`
  - or `exec_always --no-startup-id ~/.fehbg` if using `feh` to save/restore the chosen wallpaper.

Alternatives:

- `nitrogen`: GUI wallpaper picker; nice if we want browse/select UX.
- `xwallpaper`: minimal modern X11 setter; good if we want no image viewer features.
- `hsetroot` / `xsetroot`: simple solid colors, gradients, or root pixmaps; less convenient for normal image wallpapers.
- `variety`: full wallpaper rotation/downloader daemon; probably too much for a first pass.

Live-system note: none of `feh`, `nitrogen`, `xwallpaper`, `hsetroot`, `xsetroot`, or `variety` are currently in `PATH`.

### Bluetooth widget for i3bar / Polybar

Preferred path for the current dotfiles setup: **Polybar + Blueman tray applet**.

Why:

- The existing Polybar config already has `tray-position = right`, so `blueman-applet` can provide a real clickable Bluetooth tray icon without writing a custom module first.
- Blueman gives pairing, connect/disconnect, trust, and device management UI.
- This is more practical than forcing everything through text status output.

Backlog items:

- Install `blueman`.
- Autostart `blueman-applet` from the i3 session or Home Manager once the Bluetooth daemon is enabled.
- Optionally add a tiny Polybar custom script module later for text status, e.g. ` on`, ` off`, or connected device count, backed by `bluetoothctl`.

Fallback if staying with plain `i3bar` instead of Polybar:

- Consider `i3status-rust` with a Bluetooth block.
- Do not install/configure `i3status-rust` by default if Polybar remains the chosen bar; it overlaps with Polybar's role.

## Open decisions

- Should Bluetooth daemon/service management live outside this repo as host setup, or should we add a NixOS/system-level host module when this machine becomes declarative?
- Should the first pass use only the Blueman tray icon, or also include a text Polybar Bluetooth status module?

## cbox Hyprland login and configuration reloads

`bin/cbox-switch-to-hyprland-os` installs the OS-owned LightDM session and
`/usr/local/bin/cbox-start-hyprland`. The launcher keeps the compositor on Arch's
`/usr/bin` PATH and sets `HYPRLAND_CONFIG="$HOME/.config/hypr/hyprland.lua"`.
Do not replace that environment setting with `--config`: Hyprland 0.56.2
canonicalizes the command-line path at startup, pinning the login-time Nix store
file instead of following Home Manager's updated symlink on reload.

Installing the corrected launcher does not change the running compositor.
**Log out and back in when convenient before relying on configuration reloads.**
In a session started with the old `--config` launcher, `hyprctl reload` reloads
the old generation and can undo live theme or keybind changes.

The Hyprland hook starts `hypr-cbox-shell.service` after a Wayland round trip
and imports the session environment before requesting any desktop services.
Do not enable the shell on `default.target`: LightDM can start the user
manager before the compositor accepts connections. The shell and the Hyprland
portal backend also check readiness when D-Bus starts them independently.

After logging in through the corrected launcher, switch desktop themes by setting
`my.desktop.theme = "solid-gold"` or `"sourcerer"` in the cbox Home Manager config:

```sh
home-manager switch --flake .#cbox &&
  hyprctl reload &&
  pkill -USR2 -x ghostty
```

Ghostty's signal reloads configuration without closing windows. hyprlock reads the
selected palette the next time it starts. The cbox shell (bar, panels, notifications)
ships every palette and switches its own in Settings > look, independently of
`my.desktop.theme`.

The OS setup script also manages packages and LightDM configuration. Never pass
`--restart` during a live-update workflow: it ends the graphical session.

## cbox window controls and the bar in fullscreen

`Super+w` opens a window-control submap. A passive, accent-coloured Hyprland
notification stays visible throughout the sequence without taking keyboard focus.

| Key after `Super+w` | Action |
| --- | --- |
| `h` / `j` / `k` / `l` | Focus left / down / up / right |
| `m`, then `h` / `j` / `k` / `l` | Move the focused window |
| `r`, then `h` / `j` / `k` / `l` | Resize by 40 px per step |
| `f` | Toggle fullscreen |
| `t` | Toggle floating |
| `y` | Cycle the visible workspace through dwindle, master, and scrolling |
| `b` | Toggle that workspace's border, restoring its prior size |
| `g` | Enter that workspace's gap controls |
| `Shift+/` (`?`) | Show the full passive modal help |
| `/` | Open the searchable keybinding list |
| `s` | Run `sysadmin --toggle` |
| `Escape` or an unmapped key | Exit and clear the passive help |

Move, resize, and gap controls remain active for repeated adjustments. In gap
controls, `i` selects inner gaps, `o` selects outer gaps, `-` / `=` changes the
selected gaps by 1 px, and `0` toggles them off/on. Values clamp at zero; toggling
restores the last nonzero values. Adjusting disabled gaps edits their saved values
without turning them back on.

Layout, border, and gap overrides are workspace-local and temporary: reloading
the configuration or starting a new session resets them. With a scratchpad open,
these controls target the special workspace rather than its underlying desktop.
Existing direct `Super+f` and `Super+/` fullscreen bindings, scrolling/group
controls, and scratchpad bindings remain separate from the modal controls.

The bar belongs to the cbox shell (`configs/quickshell/cbox`, user service
`hypr-cbox-shell.service`). It hides for true fullscreen on its monitor, not for
maximize-only mode. Moving the pointer to the top edge of the screen reveals it
above the fullscreen window without moving any window. It stays visible while the
pointer is on the bar or one of its drop-downs, then hides when the pointer leaves.
The same edge reveal works when the bar is switched off with
`quickshell ipc -c cbox call bar hide`.

The shell is also the notification daemon in the Hyprland session; dunst remains
only for the i3 session. To restart the shell by hand:

```sh
systemctl --user restart hypr-cbox-shell.service
```

The modal implementation is `configs/hypr/window-controls.lua`; searchable help
is `bin/hypr-keybindings-menu`. The modal helper installs its bindings once per Lua
state and updates a shared action table on repeated setup. Do not remove and
reinstall live Lua bind handles on Hyprland 0.56.2; exercise structural modal
changes in a separate compositor before previewing them on the main desktop.

