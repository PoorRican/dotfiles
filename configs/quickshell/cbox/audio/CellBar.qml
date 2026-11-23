import QtQuick
import qs

// A quiet gauge: a row of thin cells filled from the left, for a signal level. The
// cells are the resolution; nothing is smoothed. Lit cells are accent, the last
// `hotCells` of them urgent (a peak meter's top), and when the thing is muted they
// are accentDim; unlit cells are a faint edge-coloured line. A gauge, not a control:
// it takes no input.
Item {
    id: root

    // 0..1; more than 1 fills the bar.
    property real value: 0
    property int cells: 45
    // The top `hotCells` cells light in the urgent colour.
    property int hotCells: 0
    // false: lit cells are dim (muted).
    property bool live: true

    readonly property int cellWidth: 3
    readonly property int cellSpacing: 3
    readonly property int filled: Math.round(Math.max(0, Math.min(1, value)) * cells)

    implicitWidth: cells * (cellWidth + cellSpacing) - cellSpacing
    implicitHeight: 10

    Repeater {
        model: root.cells

        delegate: Rectangle {
            id: cell

            required property int index

            readonly property bool lit: index < root.filled

            x: index * (root.cellWidth + root.cellSpacing)
            width: root.cellWidth
            height: root.height
            color: !lit ? Theme.edge : (!root.live ? Theme.accentDim : (index >= root.cells - root.hotCells ? Theme.urgent : Theme.accent))
        }
    }
}
