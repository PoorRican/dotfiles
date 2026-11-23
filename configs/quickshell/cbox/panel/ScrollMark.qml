import QtQuick
import qs

// The panel's scroll indicator: a 2 px bar, quiet, shown only where the content is
// longer than its view. Plain rectangles: a rule is the one thing that is not a ring.
//
//   ScrollMark { flick: list; x: parent.width - 2; y: 0; height: parent.height }
Item {
    id: root

    property Flickable flick: null
    readonly property bool needed: root.flick !== null && root.flick.contentHeight > root.flick.height + 1

    width: 2
    visible: root.needed
    opacity: root.flick !== null && (root.flick.moving || root.flick.dragging) ? 1 : 0.7

    Behavior on opacity {
        NumberAnimation { duration: Theme.durFast; easing.type: Theme.easeOut }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.edge, 0.6)
    }

    Rectangle {
        width: parent.width
        y: root.flick !== null ? Math.round(root.flick.visibleArea.yPosition * root.height) : 0
        height: root.flick !== null ? Math.max(12, Math.round(root.flick.visibleArea.heightRatio * root.height)) : 0
        color: Theme.lit
    }
}
