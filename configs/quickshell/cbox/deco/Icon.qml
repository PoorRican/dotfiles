import QtQuick
import QtQuick.Shapes
import "geometry.mjs" as Geo
import qs

// An icon: a Nerd Font glyph, or one of the few drawn icons.
//
//   Icon { glyph: "\uf2db" }                         // the microchip
//   Icon { name: "memory"; color: Theme.fg2 }       // the drawn memory module
//
// Glyphs are set in the mono font (RoleText role `icon`) at `size` px and centred in
// a size x size box. Drawn icons exist where the font has no good glyph: "memory"
// (20 x 16 at size 16, a 1.4 px line, the same weight as the font's glyphs), and
// "pill" and "pill-full" (16 x 16, the keep-awake mark, empty and full). The item's
// implicit size is the icon's.
Item {
    id: root

    property string glyph: ""
    property string name: ""
    property color color: Theme.fg2
    property int size: Theme.iconSize

    readonly property var drawing: root.name === "memory" ? Geo.memoryIcon()
        : root.name === "pill" ? Geo.pillIcon(false)
        : root.name === "pill-full" ? Geo.pillIcon(true)
        : null
    readonly property real k: root.size / 16

    implicitWidth: root.drawing !== null ? root.drawing.width * root.k : root.size
    implicitHeight: root.drawing !== null ? root.drawing.height * root.k : root.size

    RoleText {
        anchors.centerIn: parent
        visible: root.drawing === null
        role: "icon"
        text: root.glyph
        color: root.color
        font.pixelSize: root.size
    }

    Shape {
        anchors.fill: parent
        visible: root.drawing !== null
        preferredRendererType: Shape.CurveRenderer

        Band {
            polygons: root.drawing !== null ? Geo.scaled(root.drawing.polygons, root.k) : []
            color: root.color
        }
    }
}
