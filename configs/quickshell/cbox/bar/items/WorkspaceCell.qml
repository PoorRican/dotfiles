import QtQuick
import qs
import qs.deco

// One workspace of the row (WorkspacesItem): a 28 px cell with its numeral.
//
//   active    a solid accent cell with the stair cut and a dark numeral, the one mass
//             of colour in the row
//   urgent    an urgent-tinted cell with a 1 px urgent outline, an urgent numeral and
//             tick (a window there asks for attention)
//   occupied  a plain numeral over a small dimmed-accent tick
//   empty     a muted numeral
//   hot       the pointer is on it: a faint accent plate and an accent numeral
//
// It only draws; the owner binds the state and the pointer.
Item {
    id: root

    property int wsId: 1
    property bool active: false
    property bool urgent: false
    property bool occupied: false
    property bool hot: false

    // The little tick under the numeral.
    readonly property color tick: urgent ? Theme.urgent : (occupied && !active ? Theme.accentDim : "transparent")

    width: 28
    height: 28

    CutShape {
        anchors.fill: parent
        stair: true
        fillColor: root.active ? Theme.accent : (root.urgent ? Theme.urg14 : (root.hot ? Theme.acc10 : "transparent"))
        frame: root.urgent && !root.active ? "secondary" : "none"
        lineColor: Theme.urgent

        Behavior on fillColor {
            ColorAnimation {
                duration: Theme.durFast
                easing.type: Theme.easeOut
            }
        }
    }

    Rectangle {
        x: 8
        y: 22
        width: 12
        height: 2
        color: root.tick
    }

    RoleText {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.tick.a > 0 ? -2 : 0
        role: "buttonLarge"
        font.letterSpacing: 0
        font.weight: root.active || root.urgent ? Font.Bold : (root.occupied ? Font.DemiBold : Font.Medium)
        text: String(root.wsId)
        color: root.active ? Theme.bg
            : root.urgent ? Theme.urgT
            : root.hot ? Theme.accT
            : root.occupied ? Theme.fg
            : Theme.mutedT
    }
}
