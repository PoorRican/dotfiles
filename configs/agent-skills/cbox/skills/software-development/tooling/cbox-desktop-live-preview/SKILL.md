---
name: cbox-desktop-live-preview
description: Preview cbox Hyprland desktop, the cbox Quickshell shell (bar, panels, switcher, notifications), rofi, Ghostty and lock/idle changes without restarting the session, then deploy approved changes through Home Manager.
---

# cbox desktop live preview

Home Manager links live configuration to generated, read-only files. Repository edits therefore need an explicit preview, including the generated palette, before activation.

- Do not restart Hyprland, close windows, or trigger hyprlock during a preview. Ask the user to test the lock.
- Avoid `hyprctl reload` while a preview shell is running: the reload hook reasserts desktop services and can start a second shell. Check how the session was started before any reload (see the Hyprland section of the surface reference).
- Never run `Hyprland --verify-config`, and never start a second Hyprland from the session without `HYPRLAND_NO_SD_VARS=1`: both overwrite `WAYLAND_DISPLAY` in the systemd user environment, after which new user units fall back to X11. Check Lua syntax with `luac -p`. Repair with `dbus-update-activation-environment --systemd WAYLAND_DISPLAY=wayland-1`.
- Commit and deploy only with approval; keep unrelated changes out of the build and commit.

| Task | Reference |
|---|---|
| Preview desktop surfaces, capture feedback, and build or deploy an approved preview | [Surface previews and deployment](references/surface-previews.md) |
| Preview, test or debug the bar, drop-downs, side panel, switcher, overview or notifications | [cbox shell](references/cbox-shell.md) |
| Change or troubleshoot cbox lock and idle wiring | [Lock and idle](references/hyprlock-and-hypridle-deployment.md) |
