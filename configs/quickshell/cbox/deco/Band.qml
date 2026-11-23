import QtQuick
import QtQuick.Shapes

// One flat piece of the look: closed polygons filled with a colour or a gradient.
// Every line, ornament and shadow in deco/ is one of these inside a Shape; no
// ShapePath stroke is used anywhere, because a stroke cannot take a gradient or a
// fade (see geometry.mjs). A line is a ring: an outer polygon and an inner one
// wound the other way.
//
//   Shape { preferredRendererType: Shape.CurveRenderer
//       Band { polygons: Geo.ring(points, 0, 1); color: Theme.edge }
//       Band { polygons: [...]; stops: [{ pos: 0, color: a }, { pos: 1, color: b }]; x1: 0; y1: 0; x2: 100; y2: 0 }
//   }
//
// `stops` (up to four) turns the fill into a linear gradient from (x1, y1) to
// (x2, y2), or a radial one (`radial: true`) around (centerX, centerY) out to
// `radius`; all in the Shape's own pixels. Without stops the fill is `color`.
ShapePath {
    id: root

    // [[x, y], ...] polygons.
    property var polygons: []
    property color color: "transparent"

    property var stops: []
    property bool radial: false
    property real x1: 0
    property real y1: 0
    property real x2: 0
    property real y2: 0
    property real centerX: 0
    property real centerY: 0
    property real radius: 0

    // The stops padded to four by repeating the last one at the far end.
    readonly property var padded: {
        const s = root.stops.length > 0 ? root.stops.slice() : [{ pos: 0, color: root.color }];
        while (s.length < 4)
            s.push({ pos: 1, color: s[s.length - 1].color });
        return s;
    }

    readonly property LinearGradient linearFill: LinearGradient {
        x1: root.x1
        y1: root.y1
        x2: root.x2
        y2: root.y2

        GradientStop { position: root.padded[0].pos; color: root.padded[0].color }
        GradientStop { position: root.padded[1].pos; color: root.padded[1].color }
        GradientStop { position: root.padded[2].pos; color: root.padded[2].color }
        GradientStop { position: root.padded[3].pos; color: root.padded[3].color }
    }

    readonly property RadialGradient radialFill: RadialGradient {
        centerX: root.centerX
        centerY: root.centerY
        centerRadius: root.radius
        focalX: root.centerX
        focalY: root.centerY

        GradientStop { position: root.padded[0].pos; color: root.padded[0].color }
        GradientStop { position: root.padded[1].pos; color: root.padded[1].color }
        GradientStop { position: root.padded[2].pos; color: root.padded[2].color }
        GradientStop { position: root.padded[3].pos; color: root.padded[3].color }
    }

    strokeColor: "transparent"
    strokeWidth: -1
    fillColor: root.color
    fillRule: ShapePath.WindingFill
    fillGradient: root.stops.length === 0 ? null : (root.radial ? root.radialFill : root.linearFill)

    PathMultiline {
        paths: root.polygons.map(polygon => polygon.map(p => Qt.point(p[0], p[1])))
    }
}
