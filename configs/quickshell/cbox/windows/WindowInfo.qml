pragma ComponentBehavior: Bound

import QtQuick
import qs
import "util.js" as Util

// One window as the views need it: a Hyprland toplevel (Quickshell.Hyprland's
// HyprlandToplevel) with its address, workspace, geometry and application
// reduced to plain properties. Windows (windows/Windows.qml) creates one per
// toplevel and keeps it for the toplevel's lifetime, so a view can hold on to it.
//
// `ipc` is the last JSON Hyprland returned for the window. Quickshell refreshes
// it only on Windows.refresh(); everything that comes from it (geometry, the
// focus history, `mapped`) is as old as that call.
QtObject {
    id: root

    // The HyprlandToplevel.
    required property var toplevel

    readonly property var ipc: toplevel !== null && toplevel.lastIpcObject ? toplevel.lastIpcObject : ({})

    // Lowercase hex, no "0x" (Util.canon). "" until Hyprland reports it.
    readonly property string address: Util.canon(toplevel !== null ? (toplevel.address || ipc.address || "") : "")

    readonly property string title: toplevel !== null && toplevel.title ? toplevel.title : (ipc.title || "")

    // The Wayland app id (the window class).
    readonly property string appId: {
        const handle = toplevel !== null ? toplevel.wayland : null;
        return (handle !== null && handle !== undefined && handle.appId ? handle.appId : "") || ipc.class || ipc.initialClass || "";
    }

    readonly property var workspace: toplevel !== null ? toplevel.workspace : null
    readonly property int wsId: workspace !== null && workspace !== undefined ? workspace.id
        : (ipc.workspace && typeof ipc.workspace.id === "number" ? ipc.workspace.id : 0)
    readonly property string wsName: workspace !== null && workspace !== undefined ? workspace.name
        : (ipc.workspace && ipc.workspace.name ? ipc.workspace.name : "")

    // On a scratchpad (a special workspace), and which one.
    readonly property bool special: Util.isSpecial(wsName)
    readonly property string specialName: special ? Util.specialName(wsName) : ""

    // "ws:3" or "sp:magic": the overview tile the window is drawn on.
    readonly property string place: Util.placeKey(special, wsId, specialName)

    readonly property bool mapped: ipc.mapped !== false
    readonly property bool floating: ipc.floating === true
    readonly property bool urgent: toplevel !== null && toplevel.urgent === true
    readonly property bool activated: toplevel !== null && toplevel.activated === true

    // 0 is the window focused last. Large when Hyprland has not said.
    readonly property real focusHistory: typeof ipc.focusHistoryID === "number" ? ipc.focusHistoryID : 100000

    // The workspace is shown on its monitor now (its windows are drawn).
    readonly property bool visibleNow: workspace !== null && workspace !== undefined && workspace.active === true

    // ---- application ---------------------------------------------------------

    // { key, name, icon, entry, pinned } (Apps.identity).
    readonly property var app: Apps.identity(appId)

    // Lowercase text the overview filter looks in.
    readonly property string searchText: (title + " " + appId + " " + app.name).toLowerCase()

    // ---- geometry ------------------------------------------------------------

    // Not Array.isArray: the lists inside a QVariantMap reach QML as sequence objects, which it refuses.
    readonly property bool hasGeometry: ipc.at !== undefined && ipc.size !== undefined && ipc.at.length >= 2 && ipc.size.length >= 2 && ipc.size[0] > 0 && ipc.size[1] > 0

    // The monitor the window is on (Quickshell's HyprlandMonitor), possibly null.
    readonly property var monitor: toplevel !== null ? toplevel.monitor : null

    // Size of the monitor in layout pixels, and its position.
    readonly property real monW: monitor !== null && monitor !== undefined && monitor.width > 0
        ? monitor.width / Math.max(0.1, monitor.scale || 1) : (Desktop.screen ? Desktop.screen.width : 1920)
    readonly property real monH: monitor !== null && monitor !== undefined && monitor.height > 0
        ? monitor.height / Math.max(0.1, monitor.scale || 1) : (Desktop.screen ? Desktop.screen.height : 1080)
    readonly property real monX: monitor !== null && monitor !== undefined ? monitor.x : (Desktop.screen ? Desktop.screen.x : 0)
    readonly property real monY: monitor !== null && monitor !== undefined ? monitor.y : (Desktop.screen ? Desktop.screen.y : 0)

    // The window's rectangle in layout pixels relative to its monitor's top-left
    // corner. A window Hyprland has not given a geometry yet gets the middle half.
    readonly property var rel: hasGeometry
        ? ({ x: ipc.at[0] - monX, y: ipc.at[1] - monY, w: ipc.size[0], h: ipc.size[1] })
        : ({ x: monW / 4, y: monH / 4, w: monW / 2, h: monH / 2 })
}
