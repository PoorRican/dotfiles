pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.crt
import qs.dropdown

// The top bar: a layer-shell window along the top edge of the widest screen,
// Theme.barHeight tall. It knows nothing about its items; they are the three
// lists below, filled in bar/items/BarLayout.qml (that file is where an item is
// added). Items are bar/BarItem.qml types.
//
//   left    from the left edge       clock, workspaces, Drift
//   center  centred on the screen    now playing
//   right   to the right edge        tray, audio, CPU and memory, agents ...
//
// The whole bar is wrapped in the CRT surface: it warms up when shown (also at
// start) and ghosts out when hidden.
//
// Docked (BarState.docked: the user has it on, no true fullscreen window covers
// the screen) it reserves its height on the Top layer. Otherwise it is hidden, and
// the pointer reveals it: pushed against the top edge of the screen (RevealStrip),
// or over the bar or a drop-down, or a drop-down is open. A revealed bar is on the
// Overlay layer, above fullscreen windows, and reserves nothing, so windows do not
// move. BarState has the rules.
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

    Component.onCompleted: BarState.window = root

    screen: Desktop.screen
    // Stays mapped while the hide ghost decays.
    visible: BarState.shown || crt.alive
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight
    // Reserve the bar's height while docked; a revealed bar overlays.
    exclusiveZone: BarState.docked ? Theme.barHeight : 0
    color: "transparent"

    WlrLayershell.namespace: "cbox-bar"
    // Top while docked; Overlay when revealed, which is the layer a fullscreen
    // window does not hide.
    WlrLayershell.layer: BarState.docked ? WlrLayer.Top : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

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

    RevealStrip {}

    CrtSurface {
        id: crt

        anchors.fill: parent
        shown: BarState.shown
        animateInitial: true
        slide: true
        slideFrom: "top"
        grid: true

        // The pointer is over the bar: a revealed bar stays up.
        HoverHandler {
            onHoveredChanged: BarState.pointerOnBar(hovered)
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.bg
        }

        // The bar is inside the focus grab of a drop-down and of the unpinned
        // panel (so that its items stay clickable), which means a press on bare
        // bar is not "outside" to the compositor. It is outside to the user: it
        // dismisses them here. Items are above this and get their own clicks.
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

        // Bottom edge.
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Theme.border
            color: Theme.accentDim
        }

        Item {
            id: strip

            anchors.fill: parent
            anchors.bottomMargin: Theme.border
            anchors.leftMargin: Theme.pad / 2
            anchors.rightMargin: Theme.pad / 2

            Row {
                id: leftRow
                anchors.left: parent.left
                height: parent.height
            }

            Row {
                id: centerRow
                anchors.horizontalCenter: parent.horizontalCenter
                height: parent.height
            }

            Row {
                id: rightRow
                anchors.right: parent.right
                height: parent.height
            }
        }
    }
}
