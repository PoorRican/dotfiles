import QtQuick
import QtQuick.Shapes
import "geometry.mjs" as Geo
import qs

// The half-sun with its rays: the crown's foot, and the heading of the calendar.
// The horizon is the top edge of the item, with the sun at its horizontal centre.
// The disc and its thin outer arc rise above the horizon (above the item); the
// rays fan out below it, alternating long and short, and are clipped to the item.
// The rays fade with the distance from the sun.
//
//   Sunburst { width: 356; height: 120 }                        // the open calendar
//   Sunburst { width: 340; height: 170; discRadius: 12; innerRadius: 18
//              rayLength: 170; shortRayLength: 120; arcRadius: 19 }   // crown hover
//   Sunburst { width: 16; height: 8; rays: false; discRadius: 8; arc: false }   // the crown's half-sun
Item {
    id: root

    property color color: Theme.accent
    property bool rays: true
    property bool arc: true
    property real discRadius: 14
    property real arcRadius: 22
    property real innerRadius: 20
    property real rayLength: 84
    property real shortRayLength: 60
    // Degrees between rays and their width in px.
    property real rayStep: 6
    property real rayWidth: 1.2

    readonly property real cx: root.width / 2

    // The rays, clipped to the item.
    Item {
        anchors.fill: parent
        clip: true
        visible: root.rays

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            Band {
                polygons: Geo.rays(root.cx, 0, root.innerRadius, root.rayLength, root.shortRayLength, root.rayStep, root.rayWidth)
                radial: true
                centerX: root.cx
                centerY: 0
                radius: root.rayLength + 2
                color: root.color
                stops: [
                    { pos: 0, color: Theme.alpha(root.color, 0.85) },
                    { pos: 0.5, color: Theme.alpha(root.color, 0.35) },
                    { pos: 1, color: Theme.alpha(root.color, 0) }
                ]
            }
        }
    }

    // The disc and its arc, above the horizon.
    Shape {
        x: 0
        y: 0
        width: root.width
        height: 1
        preferredRendererType: Shape.CurveRenderer

        Band {
            polygons: [Geo.halfDisc(root.cx, 0, root.discRadius, 48)]
            color: root.color
        }

        Band {
            polygons: root.arc ? [Geo.halfRing(root.cx, 0, root.arcRadius - 0.5, root.arcRadius + 0.5, 64)] : []
            color: Theme.alpha(root.color, 0.6)
        }
    }
}
