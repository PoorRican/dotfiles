pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.panel

// The popups: a layer-shell window at the top right, under the bar, with the
// popups stacked in it (NotificationCenter.slots; at most five at once, the rest
// wait and show as "+N waiting"). The window is exactly as tall as the stack,
// unmapped when nothing shows, and never takes keyboard focus. shell.qml
// instantiates it; instantiating it starts the notification daemon.
PanelWindow {
    id: root

    // The dunst layout: 380 px wide, 20 px from the right edge, 20 px below the bar.
    // Below the bar whenever it is on the screen: docked, or drawn over a fullscreen
    // window while the pointer asks for it (it covers the top 33 px; a popup 20 px
    // from the edge would sit half under it). With no bar on screen they are 20 px
    // from the top edge.
    readonly property int popupWidth: 380
    readonly property int edgeGap: 20

    screen: Desktop.screen
    visible: NotificationCenter.slots.length > 0
    anchors {
        top: true
        right: true
    }
    margins {
        top: (BarState.shown ? Theme.barHeight : 0) + root.edgeGap
        right: root.edgeGap
    }
    implicitWidth: popupWidth
    implicitHeight: Math.max(1, stack.height)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "cbox-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Column {
        id: stack

        width: root.popupWidth
        spacing: Theme.pad - 2

        Repeater {
            model: ScriptModel {
                values: NotificationCenter.slots
            }

            delegate: NotificationPopup {
                id: popup

                required property var modelData

                entry: popup.modelData
                width: root.popupWidth
            }
        }

        Rectangle {
            visible: NotificationCenter.queue.length > 0
            width: waiting.implicitWidth + 2 * Theme.pad
            height: waiting.implicitHeight + Theme.pad
            color: Theme.bg
            border.width: 1
            border.color: Theme.edge

            PixelText {
                id: waiting

                anchors.centerIn: parent
                text: "+" + NotificationCenter.queue.length + " waiting"
                color: Theme.muted
            }
        }
    }
}
