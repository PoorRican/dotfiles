import QtQuick
import qs
import qs.deco

// A number between `min` and `max` in steps of `step`, drawn as a Slider with the
// value as a percentage of the range. Drag or click the slider, or press
// Left/Right, to set it; the owner answers `moved` (usually with Settings.set) and
// the row follows `value`.
SettingRow {
    id: root

    property real value: 0
    property real min: 0
    property real max: 1
    property real step: 0.1

    // false: drawn dim (the setting has no effect now); still adjustable.
    property bool live: true

    // What the row prints beside the slider; by default the position in the range.
    property string valueText: Math.round(100 * (value - min) / (max - min)) + "%"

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
        spacing: 12

        Slider {
            anchors.verticalCenter: parent.verticalCenter
            width: 190
            from: root.min
            to: root.max
            stepSize: root.step
            value: root.value
            live: root.live
            onMoved: value => root.moved(value)
        }

        RoleText {
            anchors.verticalCenter: parent.verticalCenter
            width: 44
            horizontalAlignment: Text.AlignRight
            role: "value"
            text: root.valueText
            color: root.live ? Theme.accT : Theme.mutedT
        }
    }
}
