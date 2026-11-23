import QtQuick
import qs
import qs.deco
import qs.settings

// A settings row for one output or input device: its description across the row, a
// solid diamond and the DEFAULT tag for the real default (the others a hollow
// diamond). A click, Enter or Space makes it the default for new streams; running
// streams pinned to another device stay there. The cursor is SettingRow's marked row.
SettingRow {
    id: root

    // An AudioNode.
    property var device: null
    property bool input: false

    readonly property bool isDefault: device !== null && device.isDefault

    function pick(): void {
        if (device === null)
            return;
        if (input)
            Audio.setDefaultInput(device);
        else
            Audio.setDefaultOutput(device);
    }

    // The row is as wide as the page it sits in (SettingRow asks for 440 px).
    width: parent ? parent.width : implicitWidth
    implicitHeight: 44

    onClicked: pick()
    onActivated: pick()
    onAdjusted: direction => pick()

    // The label and control areas of SettingRow are for short texts; this row uses
    // the whole width.
    Item {
        parent: root
        anchors.fill: parent

        DiamondMark {
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            kind: root.isDefault ? "solid" : "hollow"
            color: root.isDefault ? Theme.accent : Theme.mutedT
            size: 10
            lineWidth: 1.3
        }

        DefaultTag {
            id: tag

            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            visible: root.isDefault
        }

        RoleText {
            x: 42
            anchors.verticalCenter: parent.verticalCenter
            width: (tag.visible ? tag.x : parent.width - 12) - 12 - x
            role: "value"
            text: root.device !== null ? root.device.label : ""
            color: root.isDefault || root.marked ? Theme.fg : Theme.fg2
            elide: Text.ElideMiddle
        }
    }
}
