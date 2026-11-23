// The rules for when the bar is on the screen, without Quickshell or Hyprland:
// bar/BarState.qml feeds them Hyprland's JSON and reads the answers.
//
// The bar has three states:
//   docked    drawn in the layout: it reserves its height and sits on the Top layer
//   revealed  drawn over everything (Overlay layer, no reserved space) because the
//             pointer asked for it; it goes away again when the pointer has left
//   hidden    not drawn
//
// It is docked when the user wants it (Settings.barVisible) and no true fullscreen
// window is up on its monitor. Otherwise it is hidden, and the pointer can reveal
// it: pushed against the top edge of the screen, or while it is over the bar or one
// of its drop-downs, or while a drop-down is open.

// Hyprland's `fullscreen` field of a window (`hyprctl clients -j`) is its internal
// fullscreen mode: 0 none, 1 maximized (the window keeps to the area the bar
// leaves, so the bar stays), 2 fullscreen (the whole monitor), 3 both.
export const FULLSCREEN_MODES = [2, 3];

function number(value) {
    return typeof value === "number" && Number.isFinite(value) ? value : null;
}

// The numbered workspaces drawn on the monitor now: the active one, and the
// scratchpad (special workspace) that is up, if any. `monitor` is one object of
// `hyprctl monitors -j`.
export function visibleWorkspaces(monitor) {
    const ids = [];
    if (monitor === null || typeof monitor !== "object")
        return ids;
    const active = monitor.activeWorkspace;
    if (active && number(active.id) !== null)
        ids.push(active.id);
    const special = monitor.specialWorkspace;
    if (special && typeof special.name === "string" && special.name !== "" && number(special.id) !== null)
        ids.push(special.id);
    return ids;
}

// True when a mapped, visible window is in true fullscreen on one of `monitor`'s
// visible workspaces. `clients` is a list of objects of `hyprctl clients -j`
// (null entries are skipped, as are windows with no usable fields).
export function fullscreenOnMonitor(monitor, clients) {
    if (monitor === null || typeof monitor !== "object" || !Array.isArray(clients))
        return false;
    const monitorId = number(monitor.id);
    if (monitorId === null)
        return false;
    const visible = visibleWorkspaces(monitor);
    for (const client of clients) {
        if (client === null || typeof client !== "object")
            continue;
        if (!FULLSCREEN_MODES.includes(client.fullscreen))
            continue;
        if (number(client.monitor) !== monitorId)
            continue;
        if (!client.workspace || !visible.includes(client.workspace.id))
            continue;
        if (client.mapped === false || client.hidden === true)
            continue;
        return true;
    }
    return false;
}

// "docked", "revealed" or "hidden".
//   wanted    the user has the bar on (Settings.barVisible)
//   covered   a true fullscreen window is up on the bar's monitor
//   revealed  the pointer has asked for the bar
export function barState(wanted, covered, revealed) {
    if (wanted && !covered)
        return "docked";
    return revealed ? "revealed" : "hidden";
}

// Whether a revealed bar stays up: the pointer is on the top-edge strip, on the bar
// or on a drop-down, or a drop-down is open (it hangs from the bar).
export function revealHeld(edge, bar, dropDown, dropDownOpen) {
    return edge === true || bar === true || dropDown === true || dropDownOpen === true;
}
