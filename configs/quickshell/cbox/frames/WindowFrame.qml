pragma ComponentBehavior: Bound

import QtQuick
import qs
import "frames.mjs" as Logic

// Everything the overlay draws for one window: its four corners and, on a terminal, the name plate. Placed on the window's frame
// box (Logic.layout), so its children work in the frame's own px.
Item {
    id: root

    // One entry of Logic.layout().
    required property var entry
    // The window is moving: nothing is drawn.
    required property bool held
    // The wallpaper's texture, or null.
    property var wall: null

    readonly property var box: root.entry.box
    readonly property var axis: Logic.fieldAxis(root.entry.angle)
    // The border gradient's stops as plain { r, g, b }.
    readonly property var stops: Theme.windowBorderStops.map(c => ({ r: c.r, g: c.g, b: c.b }))

    x: root.box.x
    y: root.box.y
    width: root.box.w
    height: root.box.h

    Repeater {
        model: ["tl", "tr", "br", "bl"]

        delegate: CornerFrame {
            id: corner

            required property string modelData

            which: corner.modelData
            boxX: root.box.x
            boxY: root.box.y
            boxWidth: root.box.w
            boxHeight: root.box.h
            cut: root.entry.cut
            selected: root.entry.selected
            accents: root.entry.accents
            shown: root.entry.corners[corner.modelData]
            held: root.held
            axis: root.axis
            stops: root.stops
            wall: root.wall
        }
    }

    // The last plate this window had. When the entry loses its plate the Loader drops the item, but the item's own bindings are
    // evaluated once more first, and must not see null (a warning per binding, at every closed terminal).
    property var keptPlate: null

    function keepPlate(): void {
        if (root.entry.plate !== null)
            root.keptPlate = root.entry.plate;
    }

    onEntryChanged: root.keepPlate()
    Component.onCompleted: root.keepPlate()

    Loader {
        active: root.entry.plate !== null && root.keptPlate !== null

        sourceComponent: NamePlate {
            plate: root.keptPlate
            boxWidth: root.box.w
            boxHeight: root.box.h
            selected: root.entry.selected
            held: root.held
            axis: root.axis
            stops: root.stops
        }
    }
}
