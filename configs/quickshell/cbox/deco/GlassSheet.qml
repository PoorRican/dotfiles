import QtQuick
import qs

// A sheet of dark translucent glass: the surface every panel, drop-down, popup,
// the bar and the switcher is. It draws the tint, a faint sheen, the frame and
// its own soft shadow; it never blurs. The compositor blurs what is behind the
// layer surface (layer rule `blur` with `ignore_alpha` = Theme.blurAlphaThreshold),
// and it can limit that to the shape because the tint (0.78 or 0.80) is above the
// threshold everywhere inside the shape and nothing outside it is (the shadow's
// alpha never exceeds Theme.shadowAlphaMax).
//
//   GlassSheet {
//       width: 560; height: 700
//       elevation: 2            // 1 the bar, 2 panel / drop-down / switcher, 3 popups
//       frame: "primary"        // a focus surface; "secondary" for everything else
//       lit: "right"            // the leading edge, where the rim is brightest (none by default)
//       attached: "top"         // edges on the bar or a screen edge: square, no line, no shadow
//       Item { anchors.fill: parent; ... }      // content, in the sheet's own pixels
//   }
//
// The item is the sheet's box. The shadow lies outside it, in a margin that the
// layer-shell window must include: marginLeft, marginTop, marginRight and
// marginBottom say how much (zero on attached edges). Everything beyond the
// shape's edge and the shadow is fully transparent. Content is not clipped to the
// cut corners: keep it inside them, as the mockups do.
//
// frame, lit, attached, cut, cut corners, `points`, fadeLength and the line colours
// are CutShape's (see there); they are passed on through `body`.
Item {
    id: root

    property int elevation: 2
    property color tint: root.elevation === 3 ? Theme.glassPopup : Theme.glassSheet

    // Edges the sheet touches; also removes the shadow on them.
    property alias attached: body.attached
    property alias cut: body.cut
    property alias points: body.points
    property alias sides: body.sides
    property alias frame: body.frame
    property alias rim: body.rim
    property alias lit: body.lit
    property alias litColor: body.litColor
    property alias litSpan: body.litSpan
    property alias lineColor: body.lineColor
    property alias accentColor: body.accentColor
    property alias dimColor: body.dimColor
    property alias fadeLength: body.fadeLength
    property alias fadeStart: body.fadeStart
    property alias fadeAlpha: body.fadeAlpha
    property alias fadeFrom: body.fadeFrom
    property alias sheenColor: body.sheenColor
    property alias sheenAngle: body.sheenAngle
    property alias sheenStop: body.sheenStop

    // false: no shadow (a sheet inside another one).
    property bool shadow: true

    // The room the shadow needs on each side, in px.
    readonly property real marginLeft: root.shadow && body.attachedEdges.indexOf("left") < 0 ? shadowLayer.reachLeft : 0
    readonly property real marginTop: root.shadow && body.attachedEdges.indexOf("top") < 0 ? shadowLayer.reachTop : 0
    readonly property real marginRight: root.shadow && body.attachedEdges.indexOf("right") < 0 ? shadowLayer.reachRight : 0
    readonly property real marginBottom: root.shadow && body.attachedEdges.indexOf("bottom") < 0 ? shadowLayer.reachBottom : 0

    // The content goes in here; the sheet's own box.
    default property alias content: holder.data

    Shadow {
        id: shadowLayer

        anchors.fill: parent
        visible: root.shadow
        elevation: root.elevation
        cuts: body.cuts
        points: body.points
    }

    CutShape {
        id: body

        anchors.fill: parent
        fillColor: root.tint
        sheenColor: Theme.sheen
        frame: "secondary"
    }

    Item {
        id: holder

        anchors.fill: parent
    }
}
