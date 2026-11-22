pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.panel
import qs.windows

// One workspace, or one scratchpad: a label above a rectangle that stands for
// the monitor, with each window of it drawn where it is and as big as it is
// (relative to the monitor). A click on the rectangle (not on a window) goes
// to the workspace, or toggles the scratchpad; a window dropped on it moves
// there.
//
// A workspace whose windows reach past the monitor's edges (the scrolling layout
// keeps columns off screen) is drawn smaller, so that the monitor's own outline
// and every window fit; the outline is then drawn.
Item {
    id: root

    // OverviewState.
    required property var st

    // "ws:3" or "sp:magic": what drops on this tile address.
    property string place: ""

    property string label: ""

    // "workspace" or "scratchpad".
    property string kind: "workspace"

    // The WindowInfo list on this tile.
    property var windows: []

    // The workspace is the focused one.
    property bool current: false

    // A scratchpad nobody can see: label drawn in the dim accent.
    property bool empty: windows.length === 0

    // Size of the monitor the window rectangles are relative to, in layout px.
    property real viewW: Desktop.screen ? Desktop.screen.width : 1920
    property real viewH: Desktop.screen ? Desktop.screen.height : 1080

    // First capture rank of this tile's windows (earlier tiles capture first).
    property int priorityBase: 0

    readonly property real labelHeight: Theme.fontSize + Theme.pad
    readonly property real portW: width
    readonly property real portH: Math.max(1, height - labelHeight)

    readonly property bool hot: st.dropTarget === place && st.dragging !== ""

    signal activated
    signal windowClicked(var win)
    signal windowDragged(var win, real sx, real sy)
    signal windowDropped(var win, real sx, real sy)
    signal forgotten

    // Everything that has to fit: the monitor and all windows, relative to the
    // monitor's corner.
    readonly property var bounds: {
        let x0 = 0;
        let y0 = 0;
        let x1 = viewW;
        let y1 = viewH;
        for (let i = 0; i < windows.length; ++i) {
            const r = windows[i].rel;
            x0 = Math.min(x0, r.x);
            y0 = Math.min(y0, r.y);
            x1 = Math.max(x1, r.x + r.w);
            y1 = Math.max(y1, r.y + r.h);
        }
        return { x0: x0, y0: y0, x1: x1, y1: y1 };
    }

    readonly property real scale: Math.min(portW / (bounds.x1 - bounds.x0), portH / (bounds.y1 - bounds.y0))
    readonly property real offsetX: (portW - (bounds.x1 - bounds.x0) * scale) / 2 - bounds.x0 * scale
    readonly property real offsetY: (portH - (bounds.y1 - bounds.y0) * scale) / 2 - bounds.y0 * scale

    // The monitor's outline is drawn when the windows made the drawing shrink.
    readonly property bool overflows: bounds.x0 < 0 || bounds.y0 < 0 || bounds.x1 > viewW || bounds.y1 > viewH

    // ---- label -------------------------------------------------------------------------

    Item {
        id: header

        width: root.width
        height: root.labelHeight

        PixelText {
            id: title

            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: root.current ? Theme.accent : root.hot ? Theme.accent : root.kind === "scratchpad" ? Theme.accentDim : Theme.fg
        }

        PixelText {
            anchors.left: title.right
            anchors.leftMargin: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            visible: root.windows.length > 0
            text: root.windows.length === 1 ? "1 window" : root.windows.length + " windows"
            color: Theme.muted
        }

        // Forget an empty scratchpad.
        PixelText {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.kind === "scratchpad" && root.empty && root.label !== "magic"
            text: "\u00d7"
            color: forgetMouse.containsMouse ? Theme.urgent : Theme.muted

            MouseArea {
                id: forgetMouse

                anchors.fill: parent
                anchors.margins: -Theme.pad
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.forgotten()
            }
        }
    }

    // ---- the monitor -----------------------------------------------------------------------

    Rectangle {
        id: port

        y: root.labelHeight
        width: root.portW
        height: root.portH
        clip: true
        color: root.hot ? Theme.bgAlt : Theme.bg
        border.width: Theme.border
        border.color: root.hot ? Theme.accent : root.current ? Theme.accentDim : Theme.edge

        // The monitor, when windows lie outside it.
        Rectangle {
            visible: root.overflows
            x: root.offsetX
            y: root.offsetY
            width: root.viewW * root.scale
            height: root.viewH * root.scale
            color: "transparent"
            border.width: 1
            border.color: Theme.edge
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.activated()
        }

        Repeater {
            model: ScriptModel {
                values: root.windows
            }

            delegate: WindowThumb {
                id: thumb

                required property var modelData
                required property int index

                win: modelData
                st: root.st
                capture: root.st.active
                priority: root.priorityBase + index
                x: Math.round(root.offsetX + win.rel.x * root.scale)
                y: Math.round(root.offsetY + win.rel.y * root.scale)
                width: Math.max(6, Math.round(win.rel.w * root.scale))
                height: Math.max(6, Math.round(win.rel.h * root.scale))
                z: index

                onClicked: root.windowClicked(win)
                onDragMoved: (sx, sy) => root.windowDragged(win, sx, sy)
                onDropped: (sx, sy) => root.windowDropped(win, sx, sy)

                Component.onCompleted: root.thumbCreated(win.address, thumb)
                Component.onDestruction: root.thumbDestroyed(win.address, thumb)
            }
        }
    }

    // Reported to OverviewView, which finds thumbnails by window for the arrow keys.
    signal thumbCreated(string address, var item)
    signal thumbDestroyed(string address, var item)
}
