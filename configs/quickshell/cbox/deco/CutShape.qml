import QtQuick
import QtQuick.Shapes
import "geometry.mjs" as Geo
import qs

// The shape the whole look is made of: a box whose corners are cut at 45 degrees,
// with an optional fill and optional lines. Everything with a frame in the shell
// (sheets, cards, buttons, toggles, chips) is one of these.
//
//   CutShape { width: 560; height: 700; fillColor: Theme.glassSheet; frame: "primary" }
//   CutShape { width: 120; height: 36; stair: true; frame: "secondary"; lineColor: Theme.accent }
//
// Corners
//   cut        size of the cut in px: Theme.cut (16) for windows and sheets, or
//              Theme.cutSmall (8) when `stair` is on
//   stair      draw each cut as `steps` stairs, for small controls
//   attached   edges that touch the bar or a screen edge ("top", "left right"...):
//              the corners on them stay square and no line runs along them
//   cutTopLeft... override one corner
//   points     an explicit polygon instead (the crown of the bar), clockwise, with
//              `sides` naming each segment's edge for `attached`
//
// Fill: `fillColor`; `sheenColor` adds the faint diagonal sheen (see GlassSheet).
//
// Lines, all measured inward from the edge (Theme.line):
//   frame "secondary"  one line of `lineColor`: Theme.edge by default
//   frame "primary"    that rim, a 2 px `accentColor` line, a 3 px gap and a 1 px
//                      `dimColor` line: for floating surfaces that take focus
//   rim: false         no rim line; the pair moves one px out (the selected card)
//   lit                lights the rim on one leading edge ("right", "left", "top",
//                      "bottom"): `litColor` at the edge, fading to `lineColor` over
//                      `litSpan` of the box
//   fadeLength > 0     the lines start invisible at the first attached edge
//                      (`fadeFrom` names another) and reach `fadeAlpha` after
//                      that many px: the drop-down line growing out of the bar seam
//
// A gradient or a fade is a gradient fill of the line's ring, never a stroke (see
// Band.qml). Put the item on whole pixels with a whole-pixel size and every
// straight line is one crisp pixel row.
Item {
    id: root

    // ---- corners -------------------------------------------------------------
    property bool stair: false
    property real cut: stair ? Theme.cutSmall : Theme.cut
    property int steps: Theme.stairSteps
    property string attached: ""
    property bool cutTopLeft: root.attachedEdges.indexOf("top") < 0 && root.attachedEdges.indexOf("left") < 0
    property bool cutTopRight: root.attachedEdges.indexOf("top") < 0 && root.attachedEdges.indexOf("right") < 0
    property bool cutBottomRight: root.attachedEdges.indexOf("bottom") < 0 && root.attachedEdges.indexOf("right") < 0
    property bool cutBottomLeft: root.attachedEdges.indexOf("bottom") < 0 && root.attachedEdges.indexOf("left") < 0
    property var points: null
    property var sides: null

    // ---- fill ------------------------------------------------------------------
    property color fillColor: "transparent"
    property color sheenColor: "transparent"
    // CSS angle of the sheen (degrees, 180 = from the top down) and where it ends.
    property real sheenAngle: 115
    property real sheenStop: 0.42

    // ---- lines -----------------------------------------------------------------
    property string frame: "none"
    property bool rim: true
    property color lineColor: Theme.edge
    property color accentColor: Theme.accent
    property color dimColor: Theme.accentDim
    property string lit: ""
    property color litColor: Theme.lit
    // How far the lit rim reaches into the box as a fraction of its width (lit left or
    // right) or height (top or bottom).
    property real litSpan: root.lit === "left" || root.lit === "right" ? 0.65 : 0.45
    property real fadeLength: 0
    property real fadeStart: 0
    property real fadeAlpha: 1
    property string fadeFrom: ""

    // ---- derived -----------------------------------------------------------------

    readonly property var attachedEdges: Geo.edges(root.attached)

    // The box in whole pixels: a layout may hand over a fractional size, which
    // would blur the right and bottom lines.
    readonly property real boxWidth: Math.round(root.width)
    readonly property real boxHeight: Math.round(root.height)

    // The size of each corner's cut after the attached edges and the box's size are
    // taken into account: a cut never exceeds half the box.
    readonly property var cuts: {
        const c = Math.max(0, Math.min(root.cut, Math.floor(Math.min(root.boxWidth, root.boxHeight) / 2)));
        return { tl: root.cutTopLeft ? c : 0, tr: root.cutTopRight ? c : 0, br: root.cutBottomRight ? c : 0, bl: root.cutBottomLeft ? c : 0 };
    }

    // The outline actually drawn: { points, sides }.
    readonly property var shape: root.points !== null
        ? { points: root.points, sides: root.sides !== null ? root.sides : root.points.map(() => "cut") }
        : Geo.outline(root.boxWidth, root.boxHeight, root.cuts, root.stair, root.steps)

    readonly property bool framed: root.frame === "secondary" || root.frame === "primary"
    readonly property bool primary: root.frame === "primary"
    readonly property bool rimmed: root.frame === "secondary" || (root.primary && root.rim)
    readonly property bool fading: root.fadeLength > 0
    readonly property string fadeEdge: root.fadeFrom !== "" ? root.fadeFrom : (root.attachedEdges.length > 0 ? root.attachedEdges[0] : "top")

    // Where the gradient of the lines runs: from the fade edge, or from the lit edge.
    readonly property var axis: {
        const e = root.fading ? root.fadeEdge : root.lit;
        const horizontal = e === "left" || e === "right";
        const span = root.fading ? root.fadeLength : root.litSpan * (horizontal ? root.boxWidth : root.boxHeight);
        const start = root.fading ? root.fadeStart : 0;
        switch (e) {
        case "top":
            return { x1: 0, y1: start, x2: 0, y2: start + span };
        case "bottom":
            return { x1: 0, y1: root.boxHeight - start, x2: 0, y2: root.boxHeight - start - span };
        case "left":
            return { x1: start, y1: 0, x2: start + span, y2: 0 };
        case "right":
            return { x1: root.boxWidth - start, y1: 0, x2: root.boxWidth - start - span, y2: 0 };
        }
        return { x1: 0, y1: 0, x2: 0, y2: 0 };
    }

    function faded(base: color): var {
        return [
            { pos: 0, color: Qt.rgba(base.r, base.g, base.b, 0) },
            { pos: 1, color: Qt.rgba(base.r, base.g, base.b, base.a * root.fadeAlpha) }
        ];
    }

    function bands(d0: real, d1: real): var {
        return Geo.band(root.shape, d0, d1, root.attachedEdges);
    }

    // The sheen's axis: CSS gradient geometry for `sheenAngle`.
    readonly property var sheenAxis: {
        const t = root.sheenAngle * Math.PI / 180;
        const dx = Math.sin(t);
        const dy = -Math.cos(t);
        const half = (Math.abs(root.boxWidth * dx) + Math.abs(root.boxHeight * dy)) / 2;
        const cx = root.boxWidth / 2;
        const cy = root.boxHeight / 2;
        return { x1: cx - dx * half, y1: cy - dy * half, x2: cx + dx * half, y2: cy + dy * half };
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        Band {
            polygons: root.fillColor.a > 0 ? [root.shape.points] : []
            color: root.fillColor
        }

        Band {
            polygons: root.sheenColor.a > 0 ? [root.shape.points] : []
            color: root.sheenColor
            stops: [
                { pos: 0, color: root.sheenColor },
                { pos: root.sheenStop, color: Qt.rgba(root.sheenColor.r, root.sheenColor.g, root.sheenColor.b, 0) }
            ]
            x1: root.sheenAxis.x1
            y1: root.sheenAxis.y1
            x2: root.sheenAxis.x2
            y2: root.sheenAxis.y2
        }

        // The rim: the one line of a secondary frame, the outer line of a primary one.
        Band {
            polygons: root.rimmed ? root.bands(0, Theme.line.rim) : []
            color: root.lineColor
            stops: root.fading ? root.faded(root.lineColor) : (root.lit !== "" ? [{ pos: 0, color: root.litColor }, { pos: 1, color: root.lineColor }] : [])
            x1: root.axis.x1
            y1: root.axis.y1
            x2: root.axis.x2
            y2: root.axis.y2
        }

        // The pair of a primary frame: thick accent, gap, thin accentDim.
        Band {
            polygons: root.primary ? root.bands(root.rim ? Theme.line.thickFrom : Theme.lineBare.thickFrom, root.rim ? Theme.line.thickTo : Theme.lineBare.thickTo) : []
            color: root.accentColor
            stops: root.fading ? root.faded(root.accentColor) : []
            x1: root.axis.x1
            y1: root.axis.y1
            x2: root.axis.x2
            y2: root.axis.y2
        }

        Band {
            polygons: root.primary ? root.bands(root.rim ? Theme.line.thinFrom : Theme.lineBare.thinFrom, root.rim ? Theme.line.thinTo : Theme.lineBare.thinTo) : []
            color: root.dimColor
            stops: root.fading ? root.faded(root.dimColor) : []
            x1: root.axis.x1
            y1: root.axis.y1
            x2: root.axis.x2
            y2: root.axis.y2
        }
    }
}
