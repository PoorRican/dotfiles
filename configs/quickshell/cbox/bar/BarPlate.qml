import QtQuick
import qs
import qs.deco

// The highlight of a bar item (mockup: the volume item with its drop-down open):
// a faint accent plate, stair-cut at its top-left corner only, with a short 2 px
// accent underline on the bar's lower edge while the item's drop-down is open.
// Hover is the plate alone, `acc10`; open is `acc16` and the underline. Nothing
// else on the bar is boxed. The plate is the item's width; its height is the bar's
// less 7 px above and below, and the underline is inset 6 px from either end so it
// does not read as a stroke of the bar's edge.
//
//   BarPlate { anchors.fill: parent; hovered: mouse.containsMouse; active: dropDown.opened }
Item {
    id: root

    property bool hovered: false
    property bool active: false

    CutShape {
        x: 0
        y: 7
        width: root.width
        height: Theme.barHeight - 14
        stair: true
        cut: 6
        steps: 2
        cutTopLeft: true
        cutTopRight: false
        cutBottomRight: false
        cutBottomLeft: false
        fillColor: root.active ? Theme.acc16 : Theme.acc10
        opacity: root.hovered || root.active ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durFast
                easing.type: Theme.easeOut
            }
        }
    }

    Rectangle {
        x: 6
        y: Theme.barHeight - 2
        width: Math.max(0, root.width - 12)
        height: 2
        color: Theme.accent
        opacity: root.active ? 0.9 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durBase
                easing.type: Theme.easeOut
            }
        }
    }
}
