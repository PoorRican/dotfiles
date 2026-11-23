pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.deco
import qs.windows

// One workspace, or one scratchpad: an 8 px notched card with a header (the
// workspace's numeral in Poiret One, or the scratchpad's name, and how many
// windows are on it) above a recessed plate that stands for the monitor, with each
// window of it drawn where it is and as big as it is (relative to the monitor). A
// click on the card (not on a window) goes to the workspace, or toggles the
// scratchpad; a window dropped on it moves there.
//
//   at rest        faint ink fill, one edge line
//   the workspace  numeral and line in the accent: you are here
//   under pointer  accentDim line
//   hot            a window is being dragged over it and it will take it: lifted fill, accent line
//   empty          the numeral and the plate go quiet, nothing else is drawn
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

    // Nothing on it.
    property bool empty: windows.length === 0

    // Size of the monitor the window rectangles are relative to, in layout px.
    property real viewW: Desktop.screen ? Desktop.screen.width : 1920
    property real viewH: Desktop.screen ? Desktop.screen.height : 1080

    // First capture rank of this tile's windows (earlier tiles capture first).
    property int priorityBase: 0

    // Inside the card: the margin, and the header's height (the numeral is tall).
    readonly property int pad: 12
    readonly property int headerHeight: kind === "scratchpad" ? 36 : 52
    readonly property real portX: pad
    readonly property real portY: pad + headerHeight
    readonly property real portW: Math.max(1, width - 2 * pad)
    readonly property real portH: Math.max(1, height - portY - pad)

    // A window is being dragged over it and it will take it: not the tile the window is already on.
    readonly property bool hot: st.dropTarget === place && st.dragging !== "" && !windows.some(w => w.address === st.dragging)
    readonly property bool hovered: hover.hovered && st.dragging === ""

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

    HoverHandler {
        id: hover
    }

    // The card.
    CutShape {
        anchors.fill: parent
        cut: Theme.cutSmall
        fillColor: root.hot ? Theme.alpha(Theme.bgAlt, 0.55) : Theme.alpha(Theme.ink, root.empty && !root.current ? 0.45 : 0.70)

        Behavior on fillColor {
            ColorAnimation {
                duration: Theme.durFast
            }
        }
    }

    CutShape {
        anchors.fill: parent
        cut: Theme.cutSmall
        frame: "secondary"
        lineColor: root.hot ? Theme.accent
            : root.hovered || root.current ? Theme.accentDim
            : root.empty ? Theme.alpha(Theme.edge, 0.6)
            : Theme.edge

        Behavior on lineColor {
            ColorAnimation {
                duration: Theme.durFast
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }

    // ---- header ---------------------------------------------------------------------------

    Item {
        id: header

        x: root.pad + 4
        y: root.pad
        width: root.width - 2 * root.pad - 8
        height: root.headerHeight

        // A workspace is its numeral; a scratchpad its name.
        RoleText {
            id: title

            anchors.verticalCenter: parent.verticalCenter
            // Poiret One sits high in its line box; a pixel or two down makes it look centred.
            anchors.verticalCenterOffset: root.kind === "scratchpad" ? 0 : 2
            role: root.kind === "scratchpad" ? "title" : "numeral"
            text: root.label
            color: root.hot || root.current ? Theme.accT
                : root.kind === "scratchpad" ? Theme.fg2
                : root.empty ? Theme.mutedT
                : Theme.fg
            width: Math.min(implicitWidth, parent.width - (count.visible ? count.width + 16 : (forget.visible ? forget.width + 16 : 0)))
            elide: Text.ElideRight
        }

        RoleText {
            id: count

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.windows.length > 0
            role: "caption"
            text: root.windows.length === 1 ? "1 window" : root.windows.length + " windows"
            color: Theme.mutedT
        }

        // Forget an empty scratchpad.
        RoleText {
            id: forget

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.kind === "scratchpad" && root.empty && root.label !== "magic"
            role: "title"
            text: "\u00d7"
            color: forgetMouse.containsMouse ? Theme.urgT : Theme.mutedT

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

    Item {
        id: port

        x: root.portX
        y: root.portY
        width: root.portW
        height: root.portH
        clip: true

        Rectangle {
            anchors.fill: parent
            color: root.hot ? Theme.bgAlt : Theme.alpha(Theme.ink, root.empty ? 0.5 : 1)
        }

        // The monitor, when windows lie outside it.
        CutShape {
            visible: root.overflows
            x: Math.round(root.offsetX)
            y: Math.round(root.offsetY)
            width: Math.round(root.viewW * root.scale)
            height: Math.round(root.viewH * root.scale)
            cut: 0
            frame: "secondary"
            lineColor: Theme.alpha(Theme.edge, 0.7)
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

        // The plate's own line, over the windows that reach its edge.
        CutShape {
            anchors.fill: parent
            z: 100000
            cut: 0
            frame: "secondary"
            lineColor: root.hot ? Theme.accent : Theme.alpha(Theme.edge, root.empty ? 0.6 : 1)
        }
    }

    // Reported to OverviewView, which finds thumbnails by window for the arrow keys.
    signal thumbCreated(string address, var item)
    signal thumbDestroyed(string address, var item)
}
