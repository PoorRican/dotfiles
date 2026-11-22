pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.panel

// One of several named options, all shown side by side; the chosen one is in
// inverse video. Click an option, or Left/Right, to choose; the owner answers
// `picked` (usually with Settings.set) and the row follows `value`.
//
// `options`: [{ value: string, label: string, swatch: [color, ...] }]; the
// swatch is optional, a strip of small colour squares after the label.
SettingRow {
    id: root

    property string value: ""
    property var options: []

    signal picked(string value)

    function step(direction: int): void {
        if (options.length === 0)
            return;
        let index = options.findIndex(option => option.value === value);
        index = (index + direction + options.length) % options.length;
        picked(options[index].value);
    }

    onAdjusted: direction => step(direction)
    onActivated: step(1)

    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.pad / 2

        Repeater {
            model: root.options

            delegate: Item {
                id: option

                required property var modelData

                readonly property bool chosen: option.modelData.value === root.value

                width: optionRow.implicitWidth + 2 * Theme.pad
                height: Theme.fontSize + Theme.pad + 2 * Theme.border

                Rectangle {
                    anchors.fill: parent
                    color: option.chosen ? Theme.accent : (optionMouse.containsMouse ? Theme.bgAlt : "transparent")
                    border.width: Theme.border
                    border.color: option.chosen || optionMouse.containsMouse ? Theme.accent : Theme.edge
                }

                Row {
                    id: optionRow

                    anchors.centerIn: parent
                    spacing: Theme.pad / 2

                    PixelText {
                        text: option.modelData.label
                        color: option.chosen ? Theme.bg : Theme.fg
                    }

                    Repeater {
                        model: option.modelData.swatch ?? []

                        delegate: Rectangle {
                            required property var modelData

                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.fontSize - 4
                            height: Theme.fontSize - 4
                            color: modelData
                            border.width: 1
                            border.color: option.chosen ? Theme.bg : Theme.edge
                        }
                    }
                }

                MouseArea {
                    id: optionMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(option.modelData.value)
                }
            }
        }
    }
}
