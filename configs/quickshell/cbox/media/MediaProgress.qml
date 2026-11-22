import QtQuick
import qs

// The position bar: a hard-edged box filled in whole blocks (the fill moves in
// steps of `block` px, like everything else on this shell). A click asks for
// that fraction of the track, if `seekable`.
Item {
    id: root

    // 0..1
    property real value: 0
    property bool seekable: false
    property int block: 4

    signal seekRequested(real fraction)

    implicitWidth: 160
    implicitHeight: 12

    readonly property real _inner: width - 2 * Theme.border
    readonly property real _shown: Math.max(0, Math.min(1, value))

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: Theme.border
        border.color: mouse.containsMouse && root.seekable ? Theme.accent : Theme.edge
    }

    Rectangle {
        x: Theme.border
        y: Theme.border
        height: parent.height - 2 * Theme.border
        width: Math.min(root._inner, Math.round(root._shown * root._inner / root.block) * root.block)
        color: Theme.accent
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        enabled: root.seekable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        function ask(x: real): void {
            root.seekRequested(Math.max(0, Math.min(1, (x - Theme.border) / root._inner)));
        }

        onPressed: event => ask(event.x)
    }
}
