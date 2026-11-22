import QtQuick
import qs

// A row of hard cells filled from the left: a volume or a signal level. The
// cells are the resolution; nothing is smoothed.
Item {
    id: root

    // 0..1; more than 1 fills the bar.
    property real value: 0
    property int cells: 20
    // The last `hotCells` lit cells are drawn in the urgent colour (a peak meter's top).
    property int hotCells: 0
    // false: lit cells are dim (the thing is muted).
    property bool live: true

    readonly property int cellWidth: 10
    readonly property int cellSpacing: 2
    readonly property int filled: Math.round(Math.max(0, Math.min(1, value)) * cells)

    implicitWidth: cells * cellWidth + (cells - 1) * cellSpacing
    implicitHeight: Theme.fontSize

    Row {
        spacing: root.cellSpacing

        Repeater {
            model: root.cells

            delegate: Rectangle {
                id: cell

                required property int index

                readonly property bool lit: index < root.filled
                readonly property color tone: !root.live ? Theme.accentDim : (index >= root.cells - root.hotCells ? Theme.urgent : Theme.accent)

                width: root.cellWidth
                height: root.height
                color: lit ? tone : "transparent"
                border.width: 1
                border.color: lit ? tone : Theme.edge
            }
        }
    }
}
