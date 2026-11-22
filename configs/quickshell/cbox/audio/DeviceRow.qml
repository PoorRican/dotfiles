import QtQuick
import qs
import qs.panel
import qs.settings

// A settings row for one output or input device: its description across the row,
// a box that is filled for the real default. A click, Enter or Space makes it the
// default for new streams; running streams pinned to another device stay there.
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

    onClicked: pick()
    onActivated: pick()
    onAdjusted: direction => pick()

    // The label and control areas of SettingRow are for short texts; this row uses
    // the whole width.
    Item {
        parent: root
        anchors.fill: parent
        anchors.leftMargin: Theme.pad
        anchors.rightMargin: Theme.pad

        Rectangle {
            id: box

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.fontSize + 2
            height: Theme.fontSize + 2
            color: root.isDefault ? Theme.accent : "transparent"
            border.width: Theme.border
            border.color: root.isDefault || root.marked ? Theme.accent : Theme.edge

            PixelText {
                anchors.centerIn: parent
                visible: root.isDefault
                text: "x"
                color: Theme.bg
            }
        }

        PixelText {
            id: tag

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.isDefault ? "default" : ""
            color: Theme.accent
        }

        PixelText {
            anchors.left: box.right
            anchors.leftMargin: Theme.pad
            anchors.right: tag.left
            anchors.rightMargin: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            text: root.device !== null ? root.device.label : ""
            color: root.marked ? Theme.accent : (root.isDefault ? Theme.fg : Theme.muted)
            elide: Text.ElideMiddle
        }
    }
}
