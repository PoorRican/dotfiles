import QtQuick
import qs
import qs.panel

// A number between `min` and `max` in steps of `step`, drawn as a row of cells
// (one per step) with the value as a percentage of the range. Click a cell, or
// press Left/Right, to set it (clicking the last filled cell lowers it by one
// step, which is how a click reaches the minimum); the owner answers `moved`
// (usually with Settings.set) and the row follows `value`.
SettingRow {
    id: root

    property real value: 0
    property real min: 0
    property real max: 1
    property real step: 0.1

    // false: drawn dim (the setting has no effect now); still adjustable.
    property bool live: true

    readonly property int cells: Math.max(1, Math.round((max - min) / step))
    readonly property int filled: Math.round((value - min) / step)

    signal moved(real value)

    function setCells(n: int): void {
        const clamped = Math.max(0, Math.min(cells, n));
        moved(min + clamped * step);
    }

    onAdjusted: direction => setCells(filled + direction)

    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.pad

        Item {
            id: track

            anchors.verticalCenter: parent.verticalCenter
            width: cellRow.width
            height: cellRow.height

            Row {
                id: cellRow

                spacing: 2

                Repeater {
                    model: root.cells

                    delegate: Rectangle {
                        required property int index

                        width: 12
                        height: Theme.fontSize
                        color: index < root.filled ? (root.live ? Theme.accent : Theme.accentDim) : "transparent"
                        border.width: 1
                        border.color: index < root.filled ? (root.live ? Theme.accent : Theme.accentDim) : Theme.edge
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: event => {
                    const cell = Math.min(root.cells - 1, Math.floor(event.x / 14));
                    root.setCells(cell + 1 === root.filled ? cell : cell + 1);
                }
            }
        }

        PixelText {
            width: 4 * Theme.fontSize / 2 + Theme.pad
            horizontalAlignment: Text.AlignRight
            text: Math.round(100 * (root.value - root.min) / (root.max - root.min)) + "%"
            color: root.live ? Theme.fg : Theme.muted
        }
    }
}
