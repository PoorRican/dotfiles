# cbox shell

The Hyprland session's bar, drop-down panels, agent side panel, window switcher, overview and notification daemon are one Quickshell configuration: `configs/quickshell/cbox`, packaged by `nix/modules/cbox-shell.nix` (QML plus generated palettes and compiled shaders) and run as `hypr-cbox-shell.service` (`/usr/bin/quickshell -c cbox`). Quickshell, qmltermwidget and hyprsunset are pacman packages. State lives in `~/.local/state/cbox-shell/`: `settings.json` holds only the user's overrides and `sessions-<profile>.json` the agent sessions; never delete either.

Restarting the shell restarts both Hermes agents and closes Helix in the notes tab. Tell the user first and check `panel status` shows no agent `working`. Do not open the panel, overview or switcher yourself: they take the keyboard, and Enter in the panel sends a prompt to a real agent. Give the user the command.

## IPC

`quickshell ipc -c cbox call <target> <function>`; for a build elsewhere use `-p <dir>` in place of `-c cbox`.

| Target | Functions |
|---|---|
| `panel` | `toggle`, `open`, `close`, `openTab <id\|today\|n>`, `togglePin`, `status`, `crt <bool>` |
| `bar` | `toggle`, `hide`, `reveal`, `status` (`visible`, `revealed` or `hidden`) |
| `dropdown` | `open\|toggle\|close <name>`, `list`, `current` |
| `overview` | `open`, `close`, `toggle`, `status`, `layout` |
| `switcher` | `open`, `close`, `toggle`, `next`, `prev`, `release`, `commit`, `status` |

Never name an IPC function `show`: the CLI reads `ipc call <target> show` as its own `ipc show` subcommand.

## Checks without a compositor

- `/usr/lib/qt6/bin/qmllint` over the tree: only syntax errors matter; unresolved Quickshell and `qs` imports are expected.
- `bun test tests/` covers the `.mjs` logic the QML shares (Hermes adapter, calendar, bar visibility, idle override).
- Nothing outside `hermes/` may contain Hermes method or event names; the panel codes against `agent/AgentSession.qml`.
- An offscreen run (`QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software quickshell -p <copy>`) shows layout and logic only. It has no layer-shell, no Hyprland and no shaders, and a harness that loads modified copies never loads the real `shell.qml`. Give every such run scratch `XDG_STATE_HOME`, `XDG_CONFIG_HOME` and `XDG_CACHE_HOME`, a private D-Bus session, and an empty agent list so no Hermes gateway starts.

## Preview a change on the session

Two shells cannot run together: each would draw a bar and start its own agents. Build first, then swap with the user's consent.

```sh
P=${SCRATCH_DIR:-/var/tmp}/cbox-shell-preview; mkdir -p "$P"
git add -N <new files>          # the flake sees tracked files only
nix build --out-link "$P/result" '.#homeConfigurations.cbox.config.my.cboxShell.package'
systemctl --user stop hypr-cbox-shell.service
systemd-run --user --unit=cbox-shell-preview --collect /usr/bin/quickshell -p "$(readlink -f "$P/result")"
```

Within a few seconds check `systemctl --user is-active cbox-shell-preview` and its journal for `Failed to load configuration`; a load error in `shell.qml` shows only here. Then `panel status`, `bar status` and `hyprctl layers -j` (namespaces start with `cbox-`). To end, `systemctl --user stop cbox-shell-preview` and start `hypr-cbox-shell.service` again. The session bus is configured to start the managed service when a notification arrives while nothing owns the name, so do not leave both stopped for long.

For quick iteration on QML, `bin/cbox-shell-dev` fills `generated/` in the checkout so `quickshell -p <checkout>/configs/quickshell/cbox` runs with live reload; the same one-shell rule applies.

## Compositor behaviour that offscreen runs cannot show

Hyprland 0.56 decides these; confirm them on a real compositor before calling a change done.

- A layer with exclusive keyboard focus receives all pointer input, so a click outside it never reaches anything else. Surfaces that close on an outside click use on-demand focus with a Hyprland focus grab, and the bar is part of the grab so its items stay clickable. Only one grab exists at a time.
- Hyprland refuses to focus a window while a layer holds exclusive keyboard focus. A surface that closes and then focuses a window must repeat the focus command until Hyprland's own state shows it (`windows/Windows.qml`).
- A Top-layer surface is hidden while a window is fullscreen; anything that must show over fullscreen sits on the Overlay layer.
- No release bind fires for Super after `Super+Tab`. The switcher's bind starts a Lua timer that polls `hl.is_key_down`; a timer handle is disabled with `set_enabled(false)`, it cannot be cancelled.
- Unix socket paths longer than about 100 bytes are truncated or rejected. A test compositor with a long runtime directory silently loses Hyprland events.

A second Hyprland for testing must be headless, must have `HYPRLAND_NO_SD_VARS=1`, its own `XDG_RUNTIME_DIR`, a private D-Bus session and a minimal config of its own. Without the variable it overwrites `WAYLAND_DISPLAY` in the user's systemd environment.

## Notifications

The shell owns `org.freedesktop.Notifications`. `~/.local/share/dbus-1/services/org.freedesktop.Notifications.service` points the name at `hypr-cbox-shell.service`, which keeps the dunst package (kept for the i3 session) from being started in its place; after changing that file run `busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig`. Check the owner with `busctl --user status org.freedesktop.Notifications`. Preview with samples:

```sh
notify-send -u low "preview" "low"; notify-send "preview" "normal"; notify-send -u critical "preview" "critical"
```

Timeouts, do-not-disturb and per-app muting are shell settings (Settings > notifications), not Nix options.
