import QtQuick
import qs
import qs.deco
import qs.windows

// A window drawn inside a tile, at its place and size on the workspace: its
// snapshot (or its icon, when the compositor gave none) on a dark plate, a title
// strip when there is room, and a quiet frame that says what it is.
//
//   primary pair       the selected window (Enter goes to it): 2 px accent, 3 px gap,
//                      1 px accentDim, from the edge (a single 2 px accent line when
//                      the thumbnail is too small for the pair)
//   accent line        one of the highlighted application's windows (the rail)
//   accentDim line     under the pointer
//   urgent line        the window asks for attention (and a wash of urgent)
//   accent diamond     the focused window, in the corner
//   edge line          everything else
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

    // Big enough for the pair (6 px each side) round a snapshot worth looking at.
    readonly property bool roomy: width >= 110 && height >= 64

    // The finished still, for the dragged window's ghost.
    readonly property bool hasStill: snapshot.hasStill
    readonly property url stillSource: snapshot.stillSource

    opacity: dragged ? 0.3 : dim ? 0.22 : 1

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.durFast
            easing.type: Theme.easeOut
        }
    }

    WindowSnapshot {
        id: snapshot

        anchors.fill: parent
        anchors.margins: 1
        visible: !root.compact
        win: root.win
        active: root.capture && !root.compact
        priority: root.priority
        maxWidth: Math.max(64, Math.min(480, Math.ceil(root.width)))
        showTitle: false
        showPending: false
        iconSize: Math.min(32, Math.round(Math.min(root.width, root.height) / 2))
    }

    // The window is too small for a snapshot: the plate and its icon.
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        visible: root.compact
        color: Theme.bg
    }

    AppIcon {
        anchors.centerIn: parent
        visible: root.compact
        icon: root.win.app.icon
        name: root.win.app.name
        size: Math.max(8, Math.min(root.width, root.height) - 6)
    }

    // The title, when the window is big enough to carry one.
    Rectangle {
        visible: !root.compact && root.height >= 80 && root.width >= 100
        x: 1
        width: root.width - 2
        y: root.height - 1 - height
        height: label.implicitHeight + 6
        color: Theme.alpha(Theme.ink, 0.88)

        RoleText {
            id: label

            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            verticalAlignment: Text.AlignVCenter
            role: "note"
            text: root.win.title !== "" ? root.win.title : root.win.app.name
            color: root.selected ? Theme.fg : Theme.fg2
            elide: Text.ElideRight
        }
    }

    // A window that asks for attention: the urgent wash over the plate.
    Rectangle {
        anchors.fill: parent
        visible: root.win.urgent
        color: Theme.urg14
    }

    // The focused window.
    DiamondMark {
        visible: root.win.activated && !root.compact
        x: 8
        y: 8
        kind: "solid"
        size: 8
        color: Theme.accent
    }

    // The frame. A selected window takes the pair (its thick line alone when the
    // thumbnail is too small for both); the rest one line.
    CutShape {
        anchors.fill: parent
        cut: 0
        frame: root.selected ? "primary" : "secondary"
        rim: false
        dimColor: root.roomy ? Theme.accentDim : "transparent"
        lineColor: root.win.urgent ? Theme.urgent
            : root.marked ? Theme.accent
            : root.hot || root.win.activated ? Theme.accentDim
            : Theme.edge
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
