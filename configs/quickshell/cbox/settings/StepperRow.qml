import QtQuick
import qs
import qs.deco

// An integer between `min` and `max`, moved by `step` with the "-" and "+"
// buttons or Left/Right. The owner answers `moved` (usually with Settings.set)
// and the row follows `value`.
SettingRow {
    id: root

    property int value: 0
    property int min: 0
    property int max: 100
    property int step: 1
    property string unit: ""

    signal moved(int value)

    function nudge(direction: int): void {
        moved(Math.max(min, Math.min(max, value + direction * step)));
    }

    onAdjusted: direction => nudge(direction)

    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        Button {
            anchors.verticalCenter: parent.verticalCenter
            width: 32
            label: "-"
            enabled: root.value > root.min
            onClicked: root.nudge(-1)
        }

        RoleText {
            anchors.verticalCenter: parent.verticalCenter
            width: 76
            horizontalAlignment: Text.AlignHCenter
            role: "value"
            text: root.value + (root.unit !== "" ? " " + root.unit : "")
            color: Theme.fg
        }

        Button {
            anchors.verticalCenter: parent.verticalCenter
            width: 32
            label: "+"
            enabled: root.value < root.max
            onClicked: root.nudge(1)
        }
    }
}
