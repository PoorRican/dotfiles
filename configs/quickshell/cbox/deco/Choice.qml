pragma ComponentBehavior: Bound

import QtQuick
import qs

// A row of named options, one chosen: the "three-way choice" (any number of cells).
// A 38 px stair-cut group with an accentDim outline; the chosen cell is solid accent
// with a dark label, the others have a fg2 label and a faint 1 px divider (not next
// to the chosen cell). It does not choose by itself: it follows `value` and answers a
// click with `picked(value)`.
//
//   Choice {
//       value: Settings.density
//       options: [{ value: "compact", label: "Compact" }, { value: "regular", label: "Regular" }]
//       onPicked: v => Settings.set("density", v)
//   }
//
// `options`: [{ value: string, label: string, swatch: [color, ...] }]; a swatch is an
// optional strip of small colour squares after the label (the theme choice).
// `cellWidth` fixes the width of every cell; 0 sizes each to its label.
Item {
    id: root

    property string value: ""
    property var options: []
    property real cellWidth: 0

    signal picked(string value)

    readonly property int count: root.options.length
    readonly property int selected: root.options.findIndex(option => option.value === root.value)
    readonly property var selectedCell: root.selected >= 0 && root.selected < strip.cells.length ? strip.cells[root.selected] : null

    implicitWidth: strip.width
    implicitHeight: 38

    // The selected cell, as a cut shape so that it follows the group's stair corners.
    CutShape {
        id: chosen

        visible: root.selectedCell !== null
        x: root.selectedCell !== null ? root.selectedCell.x : 0
        width: root.selectedCell !== null ? root.selectedCell.width : 0
        height: root.height
        stair: true
        cutTopLeft: root.selected === 0
        cutBottomLeft: root.selected === 0
        cutTopRight: root.selected === root.count - 1
        cutBottomRight: root.selected === root.count - 1
        fillColor: root.enabled ? Theme.accent : Theme.edge

        Behavior on x {
            NumberAnimation {
                duration: Theme.durFast
                easing.type: Theme.easeOut
            }
        }
    }

    // The outline of the whole group, over the chosen cell.
    CutShape {
        anchors.fill: parent
        stair: true
        frame: "secondary"
        lineColor: root.enabled ? Theme.accentDim : Theme.edge
    }

    Row {
        id: strip

        // The geometry of each cell: { x, width }.
        readonly property var cells: {
            const out = [];
            let x = 0;
            for (let i = 0; i < repeater.count; ++i) {
                const item = repeater.itemAt(i);
                const w = item !== null ? item.width : 0;
                out.push({ x: x, width: w });
                x += w;
            }
            return out;
        }

        Repeater {
            id: repeater

            model: root.options

            delegate: Item {
                id: cell

                required property var modelData
                required property int index

                readonly property bool chosen: cell.index === root.selected
                readonly property bool hot: cellMouse.containsMouse

                width: root.cellWidth > 0 ? root.cellWidth : Math.max(72, Math.ceil(content.implicitWidth) + 36)
                height: root.height

                // The divider on the left, unless the chosen cell is on either side of it.
                Rectangle {
                    visible: cell.index > 0 && cell.index !== root.selected && cell.index - 1 !== root.selected
                    x: 0
                    y: 9
                    width: 1
                    height: cell.height - 18
                    color: Theme.edge
                }

                Row {
                    id: content

                    anchors.centerIn: parent
                    spacing: 8

                    RoleText {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "label"
                        text: cell.modelData.label
                        color: !root.enabled ? Theme.mutedT : (cell.chosen ? Theme.bg : (cell.hot ? Theme.fg : Theme.fg2))
                    }

                    Repeater {
                        model: cell.modelData.swatch ?? []

                        delegate: Rectangle {
                            required property var modelData

                            anchors.verticalCenter: parent.verticalCenter
                            width: 10
                            height: 10
                            color: modelData
                            border.width: 1
                            border.color: cell.chosen ? Theme.bg : Theme.edge
                        }
                    }
                }

                MouseArea {
                    id: cellMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: root.enabled
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(cell.modelData.value)
                }
            }
        }
    }
}
