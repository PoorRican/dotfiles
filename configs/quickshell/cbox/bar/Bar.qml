pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.crt

// The top bar: a layer-shell window along the top edge of the widest screen,
// Theme.barHeight tall, reserving that height. It knows nothing about its
// items; they are the three lists below, filled in bar/items/BarLayout.qml
// (that file is where an item is added). Items are bar/BarItem.qml types.
//
//   left    from the left edge       clock, workspaces, Drift
//   center  centred on the screen    now playing
//   right   to the right edge        tray, audio, CPU and memory, agents ...
//
// The whole bar is wrapped in the CRT surface: it warms up when shown (also at
// start) and ghosts out when hidden. Shown or hidden is Settings.barVisible
// (Theme.barVisible); the `bar` IPC target changes it.
//
// IPC (`quickshell ipc -c cbox call bar <function>`): toggle, hide, reveal,
// status. Not `show`: the CLI parses `ipc call bar show` as the `ipc show`
// subcommand. The choice is saved in the settings file.
PanelWindow {
    id: root

    // Each takes a list of items: `left: [ ClockItem {}, ... ]`.
    property alias left: leftRow.data
    property alias center: centerRow.data
    property alias right: rightRow.data

    screen: Desktop.screen
    // Stays mapped while the hide ghost decays.
    visible: Theme.barVisible || crt.alive
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight
    // Reserve the bar's height; nothing when hidden.
    exclusiveZone: Theme.barVisible ? Theme.barHeight : 0
    color: "transparent"

    WlrLayershell.namespace: "cbox-bar"
    WlrLayershell.layer: WlrLayer.Top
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
            return Theme.barVisible ? "visible" : "hidden";
        }
    }

    CrtSurface {
        id: crt

        anchors.fill: parent
        shown: Theme.barVisible
        animateInitial: true
        slide: true
        slideFrom: "top"
        grid: true

        Rectangle {
            anchors.fill: parent
            color: Theme.bg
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
