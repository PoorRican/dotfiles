pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.deco

// One of several named options, all shown side by side as a Choice; the chosen one
// is solid accent. Click an option, or Left/Right, to choose; the owner answers
// `picked` (usually with Settings.set) and the row follows `value`.
//
// `options`: [{ value: string, label: string, swatch: [color, ...] }]; the
// swatch is optional, a strip of small colour squares after the label.
SettingRow {
    id: root

    property string value: ""
    property var options: []

    signal picked(string value)

    // Wide enough for the label and every option side by side.
    implicitWidth: Math.max(440, 16 + labelWidth + 32 + choice.implicitWidth + 12)

    function step(direction: int): void {
        if (options.length === 0)
            return;
        let index = options.findIndex(option => option.value === value);
        index = (index + direction + options.length) % options.length;
        picked(options[index].value);
    }

    onAdjusted: direction => step(direction)
    onActivated: step(1)

    Choice {
        id: choice

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        value: root.value
        options: root.options
        onPicked: value => root.picked(value)
    }
}
