pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import "util.js" as Util

// The window model the window switcher and the overview share: every mapped
// window Hyprland has, most recently used first, the scratchpads, and the
// commands that act on them.
//
// Windows come from Quickshell's Hyprland service (Hyprland.toplevels); each
// toplevel is wrapped in a WindowInfo that lives as long as the toplevel does,
// so a view can hold on to one. Hyprland's JSON for a window (geometry, focus
// history) is refreshed only by refresh(); the views call it when they open.
//
// Recency: Hyprland numbers windows by focus history (`focusHistoryID`, 0 =
// focused last), but only when asked. This keeps its own list instead, moved on
// every change of Hyprland.activeToplevel, so the order is right the moment the
// switcher opens; windows it has not seen change focus are ranked by their
// focusHistoryID after the ones it has.
//
// Every command goes through Hyprland.dispatch: Lua when Hyprland runs a Lua
// config (the dispatchers of hyprland.lua), the classic dispatcher otherwise.
Singleton {
    id: root

    // ---- windows ---------------------------------------------------------------------

    property var _infos: []

    Instantiator {
        model: Hyprland.toplevels

        delegate: WindowInfo {
            required property var modelData

            toplevel: modelData
        }

        onObjectAdded: (index, object) => root._infos = root._infos.concat([object])
        onObjectRemoved: (index, object) => root._infos = root._infos.filter(info => info !== object)
    }

    // Addresses, most recently focused first.
    property var mru: []

    // Moves a window to the front of the recency list.
    function touch(address: string): void {
        const a = Util.canon(address);
        if (a === "" || (mru.length > 0 && mru[0] === a))
            return;
        mru = [a].concat(mru.filter(x => x !== a)).slice(0, 256);
    }

    Connections {
        target: Hyprland

        function onActiveToplevelChanged(): void {
            const top = Hyprland.activeToplevel;
            if (top !== null && top !== undefined)
                root.touch(top.address);
        }
    }

    Component.onCompleted: {
        const top = Hyprland.activeToplevel;
        if (top !== null && top !== undefined)
            touch(top.address);
    }

    // A singleton exists from its first use. The views call this when they are
    // created, so the recency list follows focus from the start of the shell, not
    // from the first time a view opens.
    function start(): void {
    }

    // Every mapped window that has an address, most recently used first.
    readonly property var windows: {
        const rank = {};
        for (let i = 0; i < mru.length; ++i)
            rank[mru[i]] = i;
        const list = _infos.filter(w => w.address !== "" && w.mapped);
        const key = w => rank[w.address] !== undefined ? rank[w.address] : 1000000 + w.focusHistory;
        list.sort((a, b) => key(a) - key(b) || (a.address < b.address ? -1 : 1));
        return list;
    }

    function byAddress(address: string): var {
        const a = Util.canon(address);
        const list = windows;
        for (let i = 0; i < list.length; ++i) {
            if (list[i].address === a)
                return list[i];
        }
        return null;
    }

    // The window with keyboard focus, or null.
    readonly property var active: {
        const list = windows;
        for (let i = 0; i < list.length; ++i) {
            if (list[i].activated)
                return list[i];
        }
        return null;
    }

    // Windows on the numbered workspace `id`, most recently used first.
    function onWorkspace(id: int): var {
        return windows.filter(w => !w.special && w.wsId === id);
    }

    // The focused workspace's number, 0 when unknown (or a scratchpad is up).
    readonly property int currentWorkspace: Hyprland.focusedWorkspace !== null && Hyprland.focusedWorkspace !== undefined ? Hyprland.focusedWorkspace.id : 0

    // Asks Hyprland for fresh window and workspace data. The WindowInfo
    // properties that come from it update when the answer arrives.
    function refresh(): void {
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
    }

    // refresh() after a command has had time to take effect.
    function refreshSoon(): void {
        settle.restart();
    }

    Timer {
        id: settle

        interval: 150
        onTriggered: root.refresh()
    }

    // ---- scratchpads -------------------------------------------------------------------

    // The scratchpad names to list: "magic" always, then the ones Settings
    // remembers (Hyprland forgets an empty special workspace), then any special
    // workspace that holds a window somebody put there. A special workspace a
    // tool made for itself (pk-wiki, sysadmin: its only windows are the tool's
    // own) is not listed unless Settings remembers it.
    readonly property var scratchpadNames: {
        const names = ["magic"];
        const add = n => {
            if (n !== "" && names.indexOf(n) < 0)
                names.push(n);
        };
        Settings.scratchpads.filter(n => typeof n === "string").forEach(add);
        const list = windows;
        for (let i = 0; i < list.length; ++i) {
            const w = list[i];
            if (w.special && !Util.ownedByTool(w.specialName, w.title, w.appId))
                add(w.specialName);
        }
        return names;
    }

    // [{ name, windows }]: one entry per scratchpad name, with the windows on it
    // (all of them, the tool's own included, once the scratchpad is listed).
    readonly property var scratchpads: scratchpadNames.map(name => ({ name: name, windows: windows.filter(w => w.special && w.specialName === name) }))

    // Writes the listed names to Settings, so an emptied scratchpad stays. The
    // overview calls it when it opens.
    function syncScratchpads(): void {
        if (JSON.stringify(scratchpadNames) !== JSON.stringify(Settings.scratchpads))
            Settings.set("scratchpads", scratchpadNames);
    }

    // Remembers a new scratchpad name and returns it as it was kept (see
    // Util.scratchName), or "" when `raw` is not a usable name.
    function rememberScratchpad(raw: string): string {
        const name = Util.scratchName(raw);
        if (name === "")
            return "";
        if (scratchpadNames.indexOf(name) < 0)
            Settings.set("scratchpads", scratchpadNames.concat([name]));
        return name;
    }

    // Forgets a scratchpad name that holds no windows. "magic" stays.
    function forgetScratchpad(name: string): void {
        if (name === "magic")
            return;
        Settings.set("scratchpads", Settings.scratchpads.filter(n => n !== name));
    }

    // ---- commands -----------------------------------------------------------------------

    // The dispatcher in the syntax Hyprland currently reads.
    function dispatch(lua: string, classic: string): void {
        Hyprland.dispatch(Hyprland.usingLua ? lua : classic);
    }

    function _selector(w: var): string {
        return "address:0x" + w.address;
    }

    // Goes to a window: Hyprland switches to its workspace (showing the
    // scratchpad it is on) and focuses it.
    //   Lua:     hl.dsp.focus({ window = "address:0x..." })
    //   classic: focuswindow address:0x...
    function goTo(w: var): void {
        dispatch('hl.dsp.focus({ window = "' + _selector(w) + '" })', "focuswindow " + _selector(w));
    }

    // Switches to the numbered workspace.
    //   Lua:     hl.dsp.focus({ workspace = N })
    //   classic: workspace N
    function switchWorkspace(id: int): void {
        dispatch("hl.dsp.focus({ workspace = " + id + " })", "workspace " + id);
    }

    // Moves a window to a numbered workspace without following it.
    //   Lua:     hl.dsp.window.move({ workspace = N, follow = false, window = "address:0x..." })
    //   classic: movetoworkspacesilent N,address:0x...
    function moveToWorkspace(w: var, id: int): void {
        dispatch("hl.dsp.window.move({ workspace = " + id + ", follow = false, window = \"" + _selector(w) + "\" })",
            "movetoworkspacesilent " + id + "," + _selector(w));
        refreshSoon();
    }

    // Moves a window to a scratchpad without following it.
    //   Lua:     hl.dsp.window.move({ workspace = "special:NAME", follow = false, window = "address:0x..." })
    //   classic: movetoworkspacesilent special:NAME,address:0x...
    function moveToScratchpad(w: var, name: string): void {
        const n = Util.scratchName(name);
        if (n === "")
            return;
        dispatch("hl.dsp.window.move({ workspace = \"special:" + n + "\", follow = false, window = \"" + _selector(w) + "\" })",
            "movetoworkspacesilent special:" + n + "," + _selector(w));
        refreshSoon();
    }

    // Shows or hides a scratchpad.
    //   Lua:     hl.dsp.workspace.toggle_special("NAME")
    //   classic: togglespecialworkspace NAME
    function toggleScratchpad(name: string): void {
        const n = Util.scratchName(name);
        if (n === "")
            return;
        dispatch('hl.dsp.workspace.toggle_special("' + n + '")', "togglespecialworkspace " + n);
    }
}
