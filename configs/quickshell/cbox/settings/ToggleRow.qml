import QtQuick
import qs
import qs.deco

// An on/off setting drawn as a Toggle. A click anywhere on the row, Enter or Space
// flips it; the row does not change `value` itself, the owner answers `toggled`
// (usually with Settings.set), which keeps the row bound to the setting.
SettingRow {
    id: root

    property bool value: false

    signal toggled(bool value)

    onClicked: toggled(!value)
    onActivated: toggled(!value)
    onAdjusted: direction => toggled(direction > 0)

    Toggle {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        checked: root.value
        onToggled: value => root.toggled(value)
    }
}
