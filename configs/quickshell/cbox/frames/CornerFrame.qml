pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs
import qs.deco
import "frames.mjs" as Logic

// One corner of a window's frame: the wedge the cut takes away (painted with the wallpaper behind it), the frame line along the
// cut, and the corner accent. Two shapes, so that the accent can come and go with the selection while the cut stays.
//
// The shapes are the top-left corner's (Logic.cornerShapes) moved to this corner (Logic.mirror), in a square of
// GEOM.cornerBox px at the corner of the window's frame box.
Item {
    id: root

    // "tl", "tr", "br" or "bl".
    required property string which
    // The window's frame box: where it lies on the screen, and its width and height.
    required property real boxX
    required property real boxY
    required property real boxWidth
    required property real boxHeight
    // 16 for a cut corner, 0 for a square one.
    required property int cut
    // The window is the selected one, and draws the accents.
    required property bool selected
    required property bool accents
    // This corner is not under a window that is above this one.
    required property bool shown
    // The window is moving: the corner disappears at once, and comes back with a fade when the window has settled.
    required property bool held
    // The window's border gradient: Logic.fieldAxis() of its angle, and its stops as { r, g, b }.
    required property var axis
    required property var stops
    // The wallpaper's texture (an Image), or null when there is none to paint the wedge with.
    property var wall: null

    readonly property int size: Logic.GEOM.cornerBox
    readonly property var origin: Logic.cornerOrigin(root.which, root.boxWidth, root.boxHeight, root.size)
    readonly property var shapes: Logic.cornerShapes(root.cut)

    x: root.origin[0]
    y: root.origin[1]
    width: root.size
    height: root.size

    // A polygon of the top-left corner in this corner's own square.
    function local(polygon: var): var {
        return Logic.mirror(polygon, root.which, root.size, root.size);
    }

    // The colour of the frame line: the border gradient over the polygon on the selected window, edge on the others.
    function gradient(polygon: var): var {
        const window = Logic.mirror(polygon, root.which, root.boxWidth, root.boxHeight);
        let x0 = Infinity;
        let y0 = Infinity;
        let x1 = -Infinity;
        let y1 = -Infinity;
        for (const p of window) {
            x0 = Math.min(x0, p[0]);
            y0 = Math.min(y0, p[1]);
            x1 = Math.max(x1, p[0]);
            y1 = Math.max(y1, p[1]);
        }
        return Logic.fieldGradient(root.axis, root.boxWidth, root.boxHeight, { x0, y0, x1, y1 }, root.stops, root.origin);
    }

    readonly property var lineGradient: root.cut > 0 ? root.gradient(root.shapes.line) : null
    readonly property var accentGradient: root.gradient(root.shapes.accent)

    function stopsOf(g: var): var {
        return [{ pos: 0, color: Qt.rgba(g.c0.r, g.c0.g, g.c0.b, 1) }, { pos: 1, color: Qt.rgba(g.c1.r, g.c1.g, g.c1.b, 1) }];
    }

    // ---- the cut: wedge and frame line ------------------------------------------------------

    Shape {
        id: cutShape

        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        visible: opacity > 0

        Presence {
            target: cutShape
            held: root.held
            active: root.shown && root.cut > 0
        }

        // The wallpaper under the wedge: its texture is sampled at the shape's own px, so it is moved by the shape's place on the
        // screen (a fill's transform maps the other way: texel = M^-1 * point, hence the minus).
        ShapePath {
            strokeColor: "transparent"
            strokeWidth: -1
            fillItem: root.wall
            fillTransform: Qt.matrix4x4(1, 0, 0, -(root.boxX + root.origin[0]), 0, 1, 0, -(root.boxY + root.origin[1]), 0, 0, 1, 0, 0, 0, 0, 1)
            PathPolyline {
                path: root.cut > 0 && root.wall !== null ? root.local(root.shapes.wedge).map(p => Qt.point(p[0], p[1])) : []
            }
        }

        Band {
            polygons: root.cut > 0 ? [root.local(root.shapes.line)] : []
            color: Theme.edge
            stops: root.selected && root.lineGradient !== null ? root.stopsOf(root.lineGradient) : []
            x1: root.lineGradient !== null ? root.lineGradient.x1 : 0
            y1: root.lineGradient !== null ? root.lineGradient.y1 : 0
            x2: root.lineGradient !== null ? root.lineGradient.x2 : 0
            y2: root.lineGradient !== null ? root.lineGradient.y2 : 0
        }
    }

    // ---- the corner accent --------------------------------------------------------------------

    Shape {
        id: accentShape

        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        visible: opacity > 0

        Presence {
            target: accentShape
            held: root.held
            active: root.shown && root.accents
        }

        Band {
            polygons: [root.local(root.shapes.accent)]
            color: Theme.accent
            stops: root.stopsOf(root.accentGradient)
            x1: root.accentGradient.x1
            y1: root.accentGradient.y1
            x2: root.accentGradient.x2
            y2: root.accentGradient.y2
        }
    }
}
