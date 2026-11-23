pragma ComponentBehavior: Bound

import QtQuick
import qs

// Text in one of the type roles of the look (Theme.roles). The role sets family,
// size, weight, tracking and capitals; the colour stays yours (Theme.fg by
// default, Theme.fg2 for labels, Theme.accT for accents; deco/README.md).
//
//   RoleText { role: "label"; text: "model"; color: Theme.fg2 }
//   RoleText { role: "display"; text: "21:42" }
//
// The default role is `code`, the 14 px JetBrainsMono Nerd Font of the shell
// before Lacquer, which is what PixelText was: a surface that has not been
// restyled yet keeps its metrics. A restyled surface names every role.
//
// Tracked capitals add their spacing after the last glyph too, so a centred
// label sits `tracking / 2` left of centre; `inkWidth` is the width without it.
// Poiret One's hairlines are thickened to the mockups' 0.45 px text stroke by
// drawing the text four more times, half the stroke away to each side, behind it;
// `stroke` overrides the role's value (0 = off). Any font property may still be
// set on the item and wins over the role.
Text {
    id: root

    property string role: "code"
    property real stroke: root.spec.stroke ?? 0

    readonly property var spec: Theme.roles[root.role] ?? Theme.roles.code
    readonly property real tracking: root.font.letterSpacing
    readonly property real inkWidth: root.contentWidth - root.tracking

    color: Theme.fg
    font.family: root.spec.family
    font.pixelSize: root.spec.size
    font.weight: root.spec.weight
    font.letterSpacing: root.spec.spacing * root.spec.size
    font.capitalization: root.spec.caps ? Font.AllUppercase : Font.MixedCase
    font.hintingPreference: root.spec.hinted ? Font.PreferFullHinting : Font.PreferNoHinting
    // Curve rendering for the unhinted faces: the distance-field renderer puts
    // red and green LCD fringes on Poiret One's hairlines and the tracked capitals.
    renderType: root.spec.hinted ? Text.NativeRendering : Text.CurveRendering
    textFormat: Text.PlainText
    lineHeightMode: root.spec.line > 0 ? Text.FixedHeight : Text.ProportionalHeight
    lineHeight: root.spec.line > 0 ? Math.round(root.spec.size * root.spec.line) : 1

    // The stroke: four copies of the text behind it.
    Repeater {
        model: root.stroke > 0 ? 4 : 0

        delegate: Text {
            required property int index

            x: (index === 0 ? -root.stroke : (index === 1 ? root.stroke : 0)) / 2
            y: (index === 2 ? -root.stroke : (index === 3 ? root.stroke : 0)) / 2
            z: -1
            width: root.width
            height: root.height
            text: root.text
            color: root.color
            font: root.font
            renderType: root.renderType
            textFormat: root.textFormat
            horizontalAlignment: root.horizontalAlignment
            verticalAlignment: root.verticalAlignment
            wrapMode: root.wrapMode
            elide: root.elide
        }
    }
}
