import QtQuick
import qs
import qs.panel

// An on/off setting: "[x] on" or "[ ] off". A click anywhere on the row, Enter
// or Space flips it; the row does not change `value` itself, the owner answers
// `toggled` (usually with Settings.set), which keeps the row bound to the setting.
SettingRow {
    id: root

    property bool value: false

    signal toggled(bool value)

    onClicked: toggled(!value)
    onActivated: toggled(!value)
    onAdjusted: direction => toggled(direction > 0)

    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.pad

        PixelText {
            text: root.value ? "on" : "off"
            color: root.value ? Theme.accent : Theme.muted
        }

        Rectangle {
            width: Theme.fontSize + 2
            height: Theme.fontSize + 2
            color: root.value ? Theme.accent : "transparent"
            border.width: Theme.border
            border.color: root.value ? Theme.accent : Theme.edge

            PixelText {
                anchors.centerIn: parent
                visible: root.value
                text: "x"
                color: Theme.bg
            }
        }
    }
}
