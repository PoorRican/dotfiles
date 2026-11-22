pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The desktop themes this shell can wear, from generated/themes.json.
//
// nix/modules/cbox-shell.nix renders that file from every
// configs/desktop-themes/<name>.nix (the same palettes Waybar, Hyprland, dunst
// and Ghostty use):
//
//   { "default": "<my.desktop.theme>",
//     "themes": { "<name>": { bg, bgAlt, edge, fg, muted, accent, accentDim, urgent }, ... } }
//
// Which one is worn is the Settings key `theme`; it starts as `defaultTheme`.
// bin/cbox-shell-dev fills generated/ when running from the worktree.
Singleton {
    id: root

    FileView {
        id: file
        path: Quickshell.shellPath("generated/themes.json")
        blockLoading: true
        printErrors: false
    }

    // { name: { role: "#rrggbb" } }, only the palettes that carry a `bg`, in file order.
    readonly property var themes: {
        const out = {};
        try {
            const parsed = JSON.parse(file.text());
            const all = parsed !== null && typeof parsed.themes === "object" && parsed.themes !== null ? parsed.themes : {};
            for (const name of Object.keys(all)) {
                const p = all[name];
                if (p !== null && typeof p === "object" && typeof p.bg === "string")
                    out[name] = p;
            }
        } catch (e) {
            // reported once, by onCompleted
        }
        return out;
    }

    readonly property var names: Object.keys(themes)

    // The theme `my.desktop.theme` selected when the shell was built.
    readonly property string defaultTheme: {
        try {
            const parsed = JSON.parse(file.text());
            if (typeof parsed.default === "string" && has(parsed.default))
                return parsed.default;
        } catch (e) {
            // fall through
        }
        return names.length > 0 ? names[0] : "";
    }

    readonly property bool loaded: names.length > 0

    function has(name: string): bool {
        return Object.prototype.hasOwnProperty.call(themes, name);
    }

    // The palette of `name`, or null.
    function colors(name: string): var {
        return has(name) ? themes[name] : null;
    }

    Component.onCompleted: {
        if (!loaded)
            console.warn("cbox Palettes: generated/themes.json is missing or has no palette; run bin/cbox-shell-dev (or build the Home Manager option my.cboxShell.package)");
    }
}
