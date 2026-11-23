import QtQuick
import QtQuick.Shapes
import "geometry.mjs" as Geo
import qs

// The inlaid ornament set in the gap between two bar segments: a hairline rule
// carrying a small diamond at each end and, in the middle, a frieze of chevrons
// pointing `direction` ("right" for the left group of the bar, "left" for the
// right group) that fades out at both ends. The rule and diamonds are accentDim,
// the chevrons accent. It is one of the five places ornament may appear.
//
//   Inlay { direction: "right"; width: 300 }     // height is the bar's
Item {
    id: root

    property string direction: "right"
    property color color: Theme.accent
    property color dimColor: Theme.accentDim

    // Chevron size and spacing, px.
    readonly property int step: 10
    readonly property int chevronHeight: 10
    readonly property int maxChevrons: 26

    implicitWidth: 300
    implicitHeight: Theme.barHeight

    readonly property int count: Math.max(0, Math.min(root.maxChevrons, Math.floor((root.width - 40) / root.step)))
    readonly property real friezeWidth: root.count * root.step + 2
    readonly property int midY: Math.floor(root.height / 2 - 0.5)

    // The rule.
    Rectangle {
        x: 10
        y: root.midY
        width: Math.max(0, root.width - 20)
        height: 1
        color: Theme.alpha(root.dimColor, 0.55)
    }

    DiamondMark {
        x: 0
        y: root.midY - 3
        size: 7
        color: root.dimColor
    }

    DiamondMark {
        x: root.width - 7
        y: root.midY - 3
        size: 7
        color: root.dimColor
    }

    // The frieze, centred.
    Shape {
        x: Math.round((root.width - root.friezeWidth) / 2)
        y: root.midY - 4
        width: root.friezeWidth
        height: root.chevronHeight + 1
        visible: root.count > 0
        preferredRendererType: Shape.CurveRenderer

        Band {
            polygons: Geo.frieze(root.count, root.step, root.chevronHeight, 1, root.direction)
            color: Theme.alpha(root.color, 0.8)
            stops: [
                { pos: 0, color: Theme.alpha(root.color, 0) },
                { pos: 0.22, color: Theme.alpha(root.color, 0.8) },
                { pos: 0.78, color: Theme.alpha(root.color, 0.8) },
                { pos: 1, color: Theme.alpha(root.color, 0) }
            ]
            x1: 0
            y1: 0
            x2: root.friezeWidth
            y2: 0
        }
    }
}
