import QtQuick
import QtQuick.Shapes
import "../deco/geometry.mjs" as Geo
import qs
import qs.deco

// The context gauge of the status block: a 1 px track, a 4 px bar up to the value and
// a diamond at its end, the slider's drawing without the thumb's size. It only shows.
//
//   Gauge { width: 190; value: 0.42 }
Item {
    id: root

    // 0..1
    property real value: 0
    property color tone: Theme.accent
    // A filled diamond: the value is high.
    property bool solid: false

    readonly property real at: Math.round(Math.max(0, Math.min(1, root.value)) * (root.width - 15)) + 7.5

    implicitWidth: 190
    implicitHeight: 16

    Rectangle {
        y: 8
        width: root.width
        height: 1
        color: Theme.edge
    }

    Rectangle {
        y: 6
        width: root.at
        height: 4
        color: root.tone
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        Band {
            polygons: [Geo.diamond(root.at, 8.5, 7.5)]
            color: Theme.ink
        }

        Band {
            polygons: Geo.ring(Geo.diamond(root.at, 8.5, 7.5), 0, 1.3)
            color: root.tone
        }

        Band {
            polygons: root.solid ? [Geo.diamond(root.at, 8.5, 3.5)] : []
            color: root.tone
        }
    }
}
