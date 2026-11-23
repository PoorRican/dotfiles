import QtQuick
import qs

// The position line: a 1 px edge track with a 4 px accent bar up to the current
// position, like the track of a Slider without the thumb. A click asks for that
// fraction of the track, if `seekable`; a track that cannot be sought is drawn
// in accentDim and does not answer the pointer.
Item {
    id: root

    // 0..1
    property real value: 0
    property bool seekable: false

    signal seekRequested(real fraction)

    implicitWidth: 160
    implicitHeight: 20

    readonly property real shown: Math.max(0, Math.min(1, value))
    readonly property bool hot: root.seekable && mouse.containsMouse

    Rectangle {
        x: 0
        y: Math.round(root.height / 2)
        width: root.width
        height: 1
        color: root.hot ? Theme.muted : Theme.edge
    }

    Rectangle {
        x: 0
        y: Math.round(root.height / 2) - 1
        width: Math.round(root.shown * root.width)
        height: 4
        color: !root.seekable ? Theme.accentDim : (root.hot ? Theme.accT : Theme.accent)

        Behavior on width {
            NumberAnimation {
                duration: Theme.durSlow
                easing.type: Theme.easeOut
            }
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        enabled: root.seekable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor

        function ask(x: real): void {
            root.seekRequested(Math.max(0, Math.min(1, x / root.width)));
        }

        onPressed: event => ask(event.x)
    }
}
