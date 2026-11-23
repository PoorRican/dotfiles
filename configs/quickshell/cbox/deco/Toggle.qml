import QtQuick
import QtQuick.Shapes
import "geometry.mjs" as Geo
import qs

// An on/off switch: a 64 x 30 stair-cut track with a diamond knob. On is an accent
// outline over a faint accent fill and an accent knob; off is an edge outline and a
// muted knob. The switch does not flip itself: it follows `checked` and answers a
// click with `toggled(value)`, which the owner writes back (usually to Settings).
//
//   Toggle { checked: Settings.crt; onToggled: v => Settings.set("crt", v) }
Item {
    id: root

    property bool checked: false

    signal toggled(bool value)

    readonly property bool hot: root.enabled && mouse.containsMouse

    implicitWidth: 64
    implicitHeight: 30

    CutShape {
        anchors.fill: parent
        stair: true
        fillColor: root.checked ? Theme.acc16 : (root.hot ? Theme.alpha(Theme.edge, 0.4) : "transparent")
        frame: "secondary"
        lineColor: !root.enabled ? Theme.edge : (root.checked ? Theme.accent : (root.hot ? Theme.muted : Theme.edge))
    }

    // The knob: a 22 px diamond that slides from one end to the other.
    Shape {
        x: root.checked ? root.width - 26 : 4
        y: Math.round((root.height - 22) / 2)
        width: 22
        height: 22
        preferredRendererType: Shape.CurveRenderer

        Behavior on x {
            NumberAnimation {
                duration: Theme.durBase
                easing.type: Theme.easeOut
            }
        }

        Band {
            polygons: [Geo.diamond(11, 11, 10.5)]
            color: !root.enabled ? Theme.edge : (root.checked ? Theme.accent : Theme.muted)
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }
}
