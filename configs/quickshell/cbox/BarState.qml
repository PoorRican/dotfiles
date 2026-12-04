pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import "bar/visibility.mjs" as Rules

// Whether the bar is on the screen, and how. The rules are in bar/visibility.mjs.
//
//   docked    the user has the bar on and no true fullscreen window covers its
//             monitor: it reserves its height, on the Top layer
//   revealed  it is not docked, but the pointer asked for it: pushed against the
//             top edge of the screen (bar/RevealStrip.qml), or over the bar or one
//             of its drop-downs, or a drop-down is open. It is drawn over
//             everything on the Overlay layer and reserves no space, so windows
//             do not move; it goes away shortly after the pointer has left
//   hidden    not drawn
//
// The bar (bar/Bar.qml), the reveal strip, the drop-downs (dropdown/) and the
// notification popups read this; the pointer reports go through the functions
// below. The `bar` IPC target (Bar.qml) changes Settings.barVisible, which only
// moves the bar between docked and hidden.
Singleton {
    id: root

    // ---- the answer ----------------------------------------------------------------

    readonly property string state: Rules.barState(wanted, covered, revealed)
    readonly property bool docked: state === "docked"
    readonly property bool shown: state !== "hidden"

    // ---- inputs ----------------------------------------------------------------------

    // The user has the bar on (Settings.barVisible).
    readonly property bool wanted: Settings.barVisible

    // A true fullscreen window is up on the bar's monitor (see refresh()).
    readonly property bool covered: {
        const monitor = root.monitor;
        const windows = Hyprland.toplevels.values;
        return Rules.fullscreenOnMonitor(monitor !== null && monitor !== undefined ? monitor.lastIpcObject : null, windows.map(w => w.lastIpcObject));
    }

    // The bar's window while attached to a selected output, or null: what
    // the drop-downs hang from and what their focus grabs let the pointer reach.
    property var window: null

    // Set by DropDowns: a drop-down is open.
    property bool dropDownOpen: false

    property bool revealed: false

    // The pointer is on the top-edge strip, on the bar, on a drop-down.
    property bool edgeHovered: false
    property bool barHovered: false
    readonly property bool dropDownHovered: Object.keys(_overDropDown).length > 0
    property var _overDropDown: ({})

    // ms between the pointer leaving and the bar going.
    property int hideDelay: 400

    readonly property bool held: Rules.revealHeld(edgeHovered, barHovered, dropDownHovered, dropDownOpen)

    // Hyprland's monitor for the bar's screen (same name).
    readonly property var monitor: {
        const screen = Desktop.screen;
        if (screen === null)
            return null;
        return Hyprland.monitors.values.find(m => m.name === screen.name) ?? null;
    }

    // ---- reports ---------------------------------------------------------------------

    // Output loss can unmap surfaces without delivering pointer leave events.
    function resetPointer(): void {
        edgeHovered = false;
        barHovered = false;
        _overDropDown = ({});
        revealed = false;
    }

    // The pointer touched the top edge of the screen.
    function pointerOnEdge(on: bool): void {
        edgeHovered = on;
        if (on)
            reveal();
    }

    function pointerOnBar(on: bool): void {
        barHovered = on;
        if (on)
            reveal();
    }

    // `name` is the drop-down the pointer is on or has left.
    function pointerOnDropDown(name: string, on: bool): void {
        const next = Object.assign({}, _overDropDown);
        if (on)
            next[name] = true;
        else
            delete next[name];
        _overDropDown = next;
    }

    // Asks for the bar; nothing happens while it is docked.
    function reveal(): void {
        if (!docked)
            revealed = true;
    }

    // ---- Hyprland ----------------------------------------------------------------------

    // Hyprland's JSON for windows and monitors is refreshed only on request; ask when
    // something that decides `covered` happened (Quickshell updates workspaces itself).
    function refresh(): void {
        Hyprland.refreshToplevels();
        Hyprland.refreshMonitors();
    }

    Connections {
        target: Hyprland

        function onRawEvent(event): void {
            switch (event.name) {
            case "fullscreen":
            case "openwindow":
            case "closewindow":
            case "movewindowv2":
            case "workspacev2":
            case "activewindowv2":
            case "focusedmonv2":
            case "monitoraddedv2":
            case "monitorremoved":
                refreshSoon.restart();
                break;
            }
        }
    }

    Timer {
        id: refreshSoon

        interval: 40
        onTriggered: root.refresh()
    }

    // ---- when it goes ------------------------------------------------------------------

    // `revealed` is an input of `state`, and `docked` is derived from `state`: clearing it from the handler of the change that
    // `state` is still announcing is a binding loop (a warning when a fullscreen window closes while the bar is drawn over it).
    // One turn later the change is complete.
    onDockedChanged: {
        if (docked)
            Qt.callLater(() => {
                if (root.docked)
                    root.revealed = false;
            });
    }

    onDropDownOpenChanged: {
        if (dropDownOpen)
            reveal();
    }

    Timer {
        id: hideSoon

        interval: root.hideDelay
        running: root.revealed && !root.held
        onTriggered: root.revealed = false
    }
}
