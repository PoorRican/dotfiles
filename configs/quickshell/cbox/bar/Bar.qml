pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import qs
import qs.crt
import qs.deco
import qs.dropdown

// The top bar: one layer-shell window along the top edge of the widest screen,
// holding the bar, the crown the clock hangs on and whichever drop-down is open
// as ONE piece of glass (Deco.barOutline), so the compositor blurs a single shape
// and no seam shows where they join. It knows nothing about its items; they are
// the three lists below, filled in bar/items/BarLayout.qml (that file is where an
// item is added). Items are bar/BarItem.qml types.
//
//   left    from the left edge       workspaces, the recording eye, agents
//   center  centred on the screen    the clock, which is the crown
//   right   to the right edge        now playing, memory and cpu, tray, volume ...
//
// Between the groups run the inlays, the bar's one ornament besides the crown.
//
// The window is taller than the bar: it holds the crown (16 px), the fan of rays
// that opens under the crown on hover (170 px), the soft shadow and, while a
// drop-down is open, its sheet. Everything outside the glass is transparent, and
// the window's input region (`mask`) is only the bar, the crown and the open sheet:
// the rest passes the pointer on to the windows below.
//
// Docked (BarState.docked: the user has it on, no true fullscreen window covers
// the screen) it reserves its height on the Top layer. Otherwise it is hidden, and
// the pointer reveals it: pushed against the top edge of the screen (RevealStrip),
// or over the bar or a drop-down, or a drop-down is open. A revealed bar is on the
// Overlay layer, above fullscreen windows, and reserves nothing, so windows do not
// move. BarState has the rules. The bar slides in and out, eased.
//
// While a drop-down is open the window takes the keyboard on demand and keeps its
// layer (Top while docked: the panel's and the popups' Overlay surfaces are above it,
// and a pinned panel does not shift it); the compositor's focus grab
// (dropdown/DropHost.qml) closes the drop-down on a click anywhere else.
//
// IPC (`quickshell ipc -c cbox call bar <function>`): toggle, hide, reveal,
// status ("visible" when docked, "revealed" or "hidden"). Not `show`: the CLI
// parses `ipc call bar show` as the `ipc show` subcommand. toggle, hide and reveal
// change Settings.barVisible, which is saved in the settings file; they do not
// touch the pointer reveal.
PanelWindow {
    id: root

    // Each takes a list of items: `left: [ ClockItem {}, ... ]`.
    property alias left: leftRow.data
    property alias center: centerRow.data
    property alias right: rightRow.data

    readonly property var selectedOutput: {
        const output = Desktop.screen;
        // Qt can report a nameless placeholder when the last Wayland output disappears.
        return output !== null && output.name !== "" ? output : null;
    }
    property bool outputAttached: false

    function attachOutput(): void {
        const output = selectedOutput;
        if (outputAttached || output === null)
            return;
        screen = output;
        edge.screen = output;
        DropDowns.layer = dropHost;
        outputAttached = true;
        BarState.window = root;
    }

    function detachOutput(): void {
        if (!outputAttached)
            return;
        // Release the drop-down's grab before removing its host and the bar window
        // (also used by the side panel's grab).
        DropDowns.close();
        DropDowns.drawn = null;
        DropDowns.layer = null;
        BarState.window = null;
        outputAttached = false;
        screen = null;
        edge.screen = null;
        BarState.resetPointer();
    }

    // Hyprland closes layers on the removed output. Quickshell can then have a
    // hidden native window even though the visible binding still wants true.
    // Force both layers through false and bind them to the newly selected screen
    // before showing again, after Qt finishes processing this screen change.
    onSelectedOutputChanged: {
        detachOutput();
        Qt.callLater(attachOutput);
    }
    Component.onCompleted: attachOutput()
    Component.onDestruction: {
        if (BarState.window === root)
            BarState.window = null;
    }

    // The centre line of the screen, where the crown is.
    readonly property real cx: width / 2

    // The most the items of the left row may take together: they stop short of the crown by the gap, the inlay's margins and the
    // 80 px under which the inlay is not drawn (the items that can shrink, the agents' chips, are given what is left).
    readonly property real leftRoom: root.cx - Theme.crown.outerHalf - Theme.crown.gap - 20 - 28 - 80 - 28

    // The drop-down the glass is drawn around (the open one, or the one closing),
    // and whether one is open.
    readonly property var drop: DropDowns.drawn
    readonly property bool dropOpen: DropDowns.current !== ""

    // What hangs from the bar: the crown, grown into the calendar's shaft or not,
    // and a drop-down.
    readonly property var attach: {
        const list = [];
        const d = root.drop;
        if (d !== null && d.shaft)
            list.push({ kind: "shaft", bottom: d.bottomEdge });
        else
            list.push({ kind: "crown" });
        if (d !== null && !d.shaft)
            list.push({ kind: "drop", x0: d.sheetX, x1: d.sheetX + d.sheetWidth, bottom: d.bottomEdge });
        return list;
    }
    readonly property var outline: Deco.barOutline(root.width, root.attach)

    // How far the glass reaches down, and the window: the glass, its shadow, and at
    // least the fan of rays under the crown (the half-sun at y 60, rays 170 px long).
    readonly property int glassHeight: Math.max(Theme.barHeight + Theme.crown.depth, root.drop !== null ? root.drop.bottomEdge : 0)
    readonly property int rayRoom: Theme.barHeight + Theme.crown.depth + 172

    // 0..1: how much of the bar is on screen, eased; the bar slides in from above.
    property real appear: BarState.shown ? 1 : 0

    Behavior on appear {
        NumberAnimation {
            duration: Theme.durSlow
            easing.type: Theme.easeOut
        }
    }

    // Stays mapped while the hide ghost decays, but never on a detached output.
    visible: root.outputAttached && (BarState.shown || crt.alive || appear > 0)
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Math.max(root.rayRoom, root.glassHeight + sheet.marginBottom)
    // Reserve the bar's height while docked; a revealed bar overlays.
    exclusiveZone: BarState.docked ? Theme.barHeight : 0
    color: "transparent"

    // The pointer's: the bar's strip, the crown's two steps, and the open sheet.
    mask: Region {
        Region {
            x: 0
            y: 0
            width: root.width
            height: Theme.barHeight
        }

        Region {
            x: root.cx - Theme.crown.outerHalf
            y: Theme.barHeight
            width: 2 * Theme.crown.outerHalf
            height: Theme.crown.step
        }

        Region {
            x: root.cx - Theme.crown.innerHalf
            y: Theme.barHeight + Theme.crown.step
            width: 2 * Theme.crown.innerHalf
            height: Theme.crown.depth - Theme.crown.step
        }

        Region {
            x: root.dropOpen && root.drop !== null ? root.drop.sheetX : 0
            y: root.dropOpen && root.drop !== null ? root.drop.sheetY : 0
            width: root.dropOpen && root.drop !== null ? root.drop.sheetWidth : 0
            height: root.dropOpen && root.drop !== null ? root.drop.sheetHeight : 0
        }
    }

    WlrLayershell.namespace: "cbox-bar"
    // Top while docked, whether or not a drop-down is open: a pinned side panel's
    // exclusive zone (Overlay) shifts a bar that moves up to Overlay, and the clock with
    // it. Overlay when revealed, which is the layer a fullscreen window does not hide.
    WlrLayershell.layer: BarState.docked ? WlrLayer.Top : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.dropOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    IpcHandler {
        target: "bar"

        function toggle(): void {
            Settings.barVisible = !Settings.barVisible;
        }

        function hide(): void {
            Settings.barVisible = false;
        }

        function reveal(): void {
            Settings.barVisible = true;
        }

        function status(): string {
            return BarState.docked ? "visible" : BarState.state;
        }
    }

    RevealStrip {
        id: edge

        outputAttached: root.outputAttached
    }

    CrtSurface {
        id: crt

        anchors.fill: parent
        shown: Theme.crt ? BarState.shown : (BarState.shown || root.appear > 0)
        animateInitial: true
        slide: true
        slideFrom: "top"
        grid: true

        Item {
            id: scene

            width: parent.width
            height: parent.height
            y: Theme.crt ? 0 : -Math.round((1 - root.appear) * (Theme.barHeight + Theme.crown.depth + 12))
            opacity: Theme.crt ? 1 : Math.min(1, root.appear * 2)

            // The pointer is over the bar, its crown or an open sheet: a revealed bar stays up.
            HoverHandler {
                onHoveredChanged: BarState.pointerOnBar(root.outputAttached && hovered)
            }

            // The bar, the crown and the open drop-down: one polygon, elevation 1. The
            // lines are drawn per group of its sides: the quiet hairline along the bar's
            // lower edge, the crown's steps in the dimmed accent, and the drop-down's sides
            // as one lit line that fades in from the seam, with nothing across it.
            GlassSheet {
                id: sheet

                width: root.width
                height: root.glassHeight
                elevation: 1
                frame: "none"
                points: root.outline.points
                sides: root.outline.sides
                sheenAngle: 180
                sheenStop: 0.6

                CutShape {
                    anchors.fill: parent
                    points: root.outline.points
                    sides: root.outline.sides
                    attached: "top left right crown drop"
                    frame: "secondary"
                    lineColor: Theme.rimQ
                }

                CutShape {
                    anchors.fill: parent
                    points: root.outline.points
                    sides: root.outline.sides
                    attached: "top left right bar drop"
                    frame: "secondary"
                    lineColor: Theme.accentDim
                }

                CutShape {
                    anchors.fill: parent
                    points: root.outline.points
                    sides: root.outline.sides
                    attached: "top left right bar crown"
                    frame: "secondary"
                    lineColor: Theme.lit
                    fadeFrom: "top"
                    fadeStart: Theme.barHeight + 6
                    fadeLength: 40
                    fadeAlpha: 0.8
                }
            }

            // The strip: the bar's items. A press on bare bar dismisses the open
            // drop-down and the unpinned panel: the bar is inside the focus grab (so that
            // its items stay clickable), which means a press on it is not "outside" to the
            // compositor. It is outside to the user. Items are above this and get their own
            // clicks.
            Item {
                id: strip

                width: parent.width
                height: Theme.barHeight

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons

                    onPressed: {
                        DropDowns.close();
                        const panel = Desktop.sidePanel;
                        if (panel !== null && panel.open && !panel.pinned)
                            panel.hide();
                    }
                }

                // The inlays fill the gaps between the groups and the crown.
                Inlay {
                    x: leftRow.x + leftRow.width + 28
                    width: root.cx - Theme.crown.outerHalf - Theme.crown.gap - 20 - x
                    height: Theme.barHeight
                    visible: width >= 80
                    direction: "right"
                }

                Inlay {
                    x: root.cx + Theme.crown.outerHalf + Theme.crown.gap + 20
                    width: rightRow.x - 36 - x
                    height: Theme.barHeight
                    visible: width >= 80
                    direction: "left"
                }

                Row {
                    id: leftRow

                    x: 28
                    height: parent.height
                }

                Row {
                    id: centerRow

                    anchors.horizontalCenter: parent.horizontalCenter
                    height: parent.height
                }

                Row {
                    id: rightRow

                    x: parent.width - 28 - width
                    height: parent.height
                    spacing: 10
                }
            }

            DropHost {
                id: dropHost

                width: parent.width
                height: parent.height
            }
        }
    }
}
