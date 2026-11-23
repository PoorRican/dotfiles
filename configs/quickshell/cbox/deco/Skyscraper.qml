import QtQuick
import QtQuick.Shapes
import "geometry.mjs" as Geo
import qs

// The skyscraper drawing: one stepped silhouette of setback towers with a spire and
// vertical flutes, drawn faintly and fading away towards its base. It is the only
// picture in the shell (the panel's empty state). The item is as big as the drawing
// (472 x 520 at scale 1), the base on its bottom edge.
//
//   Skyscraper { scale: 0.84 }          // the panel
Item {
    id: root

    property color color: Theme.accent
    // Named `drawScale`, not `scale`, which would scale the whole item.
    property real drawScale: 0.84

    readonly property var drawing: Geo.skyline(root.drawScale)

    implicitWidth: root.drawing.width
    implicitHeight: root.drawing.height

    // From the apex (alpha `strong`) to the base (0).
    function fade(strong: real): var {
        return [{ pos: 0, color: Theme.alpha(root.color, strong) }, { pos: 1, color: Theme.alpha(root.color, 0) }];
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        // The body.
        Band {
            polygons: [root.drawing.silhouette]
            color: Theme.alpha(root.color, 0.12)
            stops: root.fade(0.12)
            x1: 0
            y1: 0
            x2: 0
            y2: root.height
        }

        // The outline, its spire and the flutes: 1 px lines.
        Band {
            polygons: Geo.ring(root.drawing.silhouette, -0.5, 0.5)
                .concat([Geo.segment(root.drawing.spire[0][0], root.drawing.spire[0][1], root.drawing.spire[1][0], root.drawing.spire[1][1], 1)])
                .concat([Geo.segment(root.drawing.spire[1][0], root.drawing.spire[1][1], root.drawing.spire[2][0], root.drawing.spire[2][1], 1)])
            color: Theme.alpha(root.color, 0.5)
            stops: root.fade(0.5)
            x1: 0
            y1: 0
            x2: 0
            y2: root.height
        }

        Band {
            polygons: root.drawing.flutes.map(f => Geo.segment(f[0], f[1], f[2], f[3], 1))
            color: Theme.alpha(root.color, 0.3)
            stops: root.fade(0.3)
            x1: 0
            y1: 0
            x2: 0
            y2: root.height
        }
    }
}
