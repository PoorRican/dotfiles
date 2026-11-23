pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs
import qs.deco
import "frames.mjs" as Logic

// The name plate on the top edge of a terminal window: a small notched plate carrying a short title in capitals. On the selected
// window its frame is in the border gradient (the plate sits where the field is), on the others it is dimmed.
Item {
    id: root

    // { text, x, y, w, h, show } from Logic.layout(); x and y are in the window's frame box.
    required property var plate
    required property real boxWidth
    required property real boxHeight
    required property bool selected
    required property bool held
    required property var axis
    required property var stops

    x: root.plate.x
    y: root.plate.y
    width: root.plate.w
    height: root.plate.h

    visible: opacity > 0

    Presence {
        target: root
        held: root.held
        active: root.plate.show
    }

    readonly property var shapes: Logic.plateShapes(root.width, root.height)

    // The border gradient over the plate (its two ends), when the window is selected.
    readonly property var field: Logic.fieldGradient(root.axis, root.boxWidth, root.boxHeight,
        { x0: root.plate.x, y0: root.plate.y, x1: root.plate.x + root.plate.w, y1: root.plate.y + root.plate.h },
        root.stops, [root.plate.x, root.plate.y])

    readonly property color fieldStart: Qt.rgba(root.field.c0.r, root.field.c0.g, root.field.c0.b, 1)
    readonly property color fieldEnd: Qt.rgba(root.field.c1.r, root.field.c1.g, root.field.c1.b, 1)

    // Fill: recessed (the ink plane), tinted by the accent on the selected window.
    readonly property color fillTop: root.selected ? Theme.mix(Theme.accent, 0.20, Theme.ink) : Theme.mix(Theme.edge, 0.55, Theme.ink)
    readonly property color fillBottom: root.selected ? Theme.mix(Theme.accentDim, 0.26, Theme.ink) : Theme.mix(Theme.edge, 0.30, Theme.ink)

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        Band {
            polygons: [root.shapes.outline]
            color: root.fillTop
            stops: [{ pos: 0, color: root.fillTop }, { pos: 1, color: root.fillBottom }]
            x1: 0
            y1: 0
            x2: 0
            y2: root.height
        }

        Band {
            polygons: root.shapes.thick
            color: Theme.edge
            stops: root.selected ? [{ pos: 0, color: root.fieldStart }, { pos: 1, color: root.fieldEnd }] : []
            x1: root.field.x1
            y1: root.field.y1
            x2: root.field.x2
            y2: root.field.y2
        }

        Band {
            polygons: root.shapes.thin
            color: root.selected ? Theme.accent : Theme.alpha(Theme.edge, 0.6)
            stops: root.selected ? [{ pos: 0, color: root.fieldStart }, { pos: 1, color: root.fieldEnd }] : []
            x1: root.field.x1
            y1: root.field.y1
            x2: root.field.x2
            y2: root.field.y2
        }
    }

    RoleText {
        id: label

        role: "label"
        text: root.plate.text
        color: root.selected ? Theme.accT : Theme.mutedT
        elide: Text.ElideMiddle
        width: Math.min(root.width - 2 * 28, implicitWidth)
        // Tracked capitals carry their spacing after the last glyph too: centre the ink.
        x: Math.round((root.width - label.inkWidth) / 2)
        y: Math.round((root.height - label.implicitHeight) / 2)
    }
}
