import QtQuick
import qs
import qs.panel

// One output or input device in the audio drop-down. A box marks the real
// default (what PipeWire uses now, not what was asked for); a click, Enter or
// Space makes the device the default for new streams.
AudioEntry {
    id: root

    // An AudioNode.
    property var device: null
    // An input device (the default being picked is the input).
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
        color: root.isDefault ? Theme.fg : (root.marked ? Theme.accent : Theme.muted)
        elide: Text.ElideMiddle
    }
}
