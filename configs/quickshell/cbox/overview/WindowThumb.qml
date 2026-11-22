pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.panel
import qs.windows

// A window drawn inside a tile, at its place and size on the workspace: its
// snapshot (or its icon, when the compositor gave none), a title strip when
// there is room, and a border that says what it is.
//
//   white + accent   the selected window (Enter goes to it)
//   accent           under the pointer, or one of the highlighted application's windows
//   urgent           the window asks for attention
//   dim accent       the focused window
//
// A click goes to the window. A press that moves past a few pixels is a drag:
// the tile it is let go over takes the window. The thumbnail only reports the
// pointer (`dragMoved`, `dropped`, in window coordinates); Overview decides what
// it means.
Item {
    id: root

    required property var win

    // OverviewState.
    required property var st

    // Lower captures first, and whether capturing is allowed (the overview is up).
    property int priority: 0
    property bool capture: true

    signal clicked
    signal dragMoved(real sx, real sy)
    signal dropped(real sx, real sy)

    readonly property bool selected: st.selected === win.address
    readonly property bool dim: st.dimmed(win)
    readonly property bool marked: st.marked(win)
    readonly property bool dragged: st.dragging === win.address
    readonly property bool hot: mouse.containsMouse && st.dragging === ""

    // Too small for a snapshot: the icon alone.
    readonly property bool compact: width < 72 || height < 44

    opacity: dragged ? 0.3 : dim ? 0.22 : 1

    Rectangle {
        anchors.fill: parent
        color: Theme.bgAlt
    }

    WindowSnapshot {
        anchors.fill: parent
        anchors.margins: Theme.border
        visible: !root.compact
        win: root.win
        active: root.capture && !root.compact
        priority: root.priority
        maxWidth: Math.max(64, Math.min(480, Math.ceil(root.width)))
        showTitle: false
        iconSize: Math.min(32, Math.round(Math.min(root.width, root.height) / 2))
    }

    AppIcon {
        anchors.centerIn: parent
        visible: root.compact
        icon: root.win.app.icon
        name: root.win.app.name
        size: Math.max(8, Math.min(root.width, root.height) - 2 * Theme.border - 2)
    }

    // The title, when the window is big enough to carry one.
    Rectangle {
        visible: !root.compact && root.height >= 80 && root.width >= 100
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Theme.border
        height: label.implicitHeight + 4
        color: Theme.bg
        opacity: 0.85

        PixelText {
            id: label

            anchors.fill: parent
            anchors.leftMargin: 4
            anchors.rightMargin: 4
            verticalAlignment: Text.AlignVCenter
            text: root.win.title !== "" ? root.win.title : root.win.app.name
            font.pixelSize: Theme.fontSize - 2
            elide: Text.ElideRight
        }
    }

    // The focused window.
    Rectangle {
        visible: root.win.activated
        x: Theme.border
        y: Theme.border
        width: 6
        height: 6
        color: Theme.accent
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: Theme.border
        border.color: root.selected ? Theme.fg
            : root.win.urgent ? Theme.urgent
            : root.hot || root.marked ? Theme.accent
            : root.win.activated ? Theme.accentDim
            : Theme.edge
    }

    Rectangle {
        visible: root.selected
        anchors.fill: parent
        anchors.margins: Theme.border
        color: "transparent"
        border.width: Theme.border
        border.color: Theme.accent
    }

    MouseArea {
        id: mouse

        property real pressX: 0
        property real pressY: 0

        // The press became a drag. Stays set through the `clicked` that follows the
        // release, so a drop is not also a click; the next press clears it.
        property bool dragging: false

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        cursorShape: dragging && pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        onPressed: event => {
            pressX = event.x;
            pressY = event.y;
            dragging = false;
        }

        onPositionChanged: event => {
            if (!pressed)
                return;
            if (!dragging && Math.abs(event.x - pressX) + Math.abs(event.y - pressY) > 10)
                dragging = true;
            if (dragging) {
                const p = mapToItem(null, event.x, event.y);
                root.dragMoved(p.x, p.y);
            }
        }

        onReleased: event => {
            if (dragging) {
                const p = mapToItem(null, event.x, event.y);
                root.dropped(p.x, p.y);
            }
        }

        onClicked: {
            if (!dragging)
                root.clicked();
        }

        onCanceled: dragging = false
    }
}
