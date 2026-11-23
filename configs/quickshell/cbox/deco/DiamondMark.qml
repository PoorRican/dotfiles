import QtQuick
import QtQuick.Shapes
import "geometry.mjs" as Geo
import qs

// The diamond marks. A diamond is the look's one bullet: agent state, selected
// tab, slider thumb, toggle knob.
//
//   DiamondMark { kind: "solid" }                  // 8 px, accent
//   DiamondMark { kind: "hollow"; color: Theme.accentDim }   // 9 px ring, "ready"
//   DiamondMark { kind: "rising" }                 // 25 x 8: three diamonds at 28, 60
//                                                  // and 100%, "working"
//
// `size` is the height; the item is as wide as it needs (rising: 25 / 8 of it).
Item {
    id: root

    property string kind: "solid"
    property color color: Theme.accent
    property real size: root.kind === "hollow" ? 9 : 8
    // The line of a hollow diamond, px.
    property real lineWidth: 1.4

    implicitWidth: root.kind === "rising" ? root.size * 25 / 8 : root.size
    implicitHeight: root.size

    readonly property real r: root.size / 2

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        Band {
            polygons: root.kind === "solid" ? [Geo.diamond(root.r, root.r, root.r)] : []
            color: root.color
        }

        Band {
            polygons: root.kind === "hollow" ? Geo.ring(Geo.diamond(root.r, root.r, root.r), 0, root.lineWidth) : []
            color: root.color
        }

        // Rising: three diamonds 8.5 px apart (at size 8), at 28, 60 and 100% opacity.
        Band {
            polygons: root.kind === "rising" ? [Geo.diamond(root.r, root.r, root.r)] : []
            color: Theme.alpha(root.color, root.color.a * 0.28)
        }

        Band {
            polygons: root.kind === "rising" ? [Geo.diamond(root.r + root.size * 8.5 / 8, root.r, root.r)] : []
            color: Theme.alpha(root.color, root.color.a * 0.6)
        }

        Band {
            polygons: root.kind === "rising" ? [Geo.diamond(root.r + root.size * 17 / 8, root.r, root.r)] : []
            color: root.color
        }
    }
}
