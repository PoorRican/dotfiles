.pragma library

// Pure helpers of windows/, switcher/ and overview/: no Quickshell types, so
// every function here can be reasoned about (and tested) on its own.

// Hyprland window address as one comparable string: lowercase hex, no "0x".
// Quickshell's HyprlandToplevel.address has no prefix, the IPC JSON has one.
function canon(address) {
    const s = String(address === undefined || address === null ? "" : address).toLowerCase();
    return s.startsWith("0x") ? s.slice(2) : s;
}

// Special workspaces ("scratchpads") are named "special:<name>"; the unnamed one is "special".
function isSpecial(workspaceName) {
    const n = String(workspaceName || "");
    return n === "special" || n.startsWith("special:");
}

function specialName(workspaceName) {
    const n = String(workspaceName || "");
    return n.startsWith("special:") ? n.slice(8) : "special";
}

// A scratchpad name the dispatchers can carry: letters, digits, ".", "_", "-".
// Spaces become "-"; anything else is dropped. "" means the name is unusable.
function scratchName(raw) {
    const s = String(raw || "").trim().replace(/\s+/g, "-").replace(/[^A-Za-z0-9._-]/g, "");
    return s.length > 0 && s.length <= 32 && s !== "special" ? s : "";
}

// A special workspace that a tool created for itself (pk-wiki, sysadmin) holds a
// window named after it: the title starts with the workspace name, or the
// window class ends with it ("com.cbox.sysadmin").
function ownedByTool(specialWorkspace, title, appId) {
    const name = String(specialWorkspace || "").toLowerCase();
    if (name === "")
        return false;
    if (String(title || "").toLowerCase().startsWith(name))
        return true;
    const cls = String(appId || "").toLowerCase();
    return cls.slice(cls.lastIndexOf(".") + 1) === name;
}

// Desktop entry id without ".desktop", lowercase.
function stem(desktopId) {
    return String(desktopId || "").replace(/\.desktop$/i, "").toLowerCase();
}

// "md.obsidian.Obsidian" -> "obsidian".
function lastSegment(s) {
    const str = String(s || "");
    return str.slice(str.lastIndexOf(".") + 1);
}

// JetBrains Toolbox rewrites its desktop files with a new UUID suffix
// ("jetbrains-pycharm-ab09f8ba-4c93-4cf9-bec5-8c5037c98ae6"); a pin must not
// carry it.
function stripToolboxSuffix(id) {
    return String(id || "").replace(/-[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i, "");
}

// A window's place in the overview: "ws:<n>" or "sp:<name>".
function placeKey(special, wsId, specialWorkspace) {
    return special ? "sp:" + specialWorkspace : "ws:" + wsId;
}
