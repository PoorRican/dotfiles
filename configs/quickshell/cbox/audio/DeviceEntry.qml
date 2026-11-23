import QtQuick
import qs
import qs.deco

// One output or input device in the audio drop-down. A solid diamond, the plate and
// the DEFAULT tag mark the real default (what PipeWire uses now, not what was asked
// for); the others carry a hollow diamond. A click, Enter or Space makes the device
// the default for new streams. The title is the device's description; the line under
// it is what the device calls itself (its nickname) when that adds something.
AudioEntry {
    id: root

    // An AudioNode.
    property var device: null
    // An input device (the default being picked is the input).
    property bool input: false

    readonly property bool isDefault: device !== null && device.isDefault

    // The nickname, unless it only repeats the description.
    readonly property string detail: {
        if (device === null || !device.node)
            return "";
        const nick = device.node.nickname ?? "";
        return nick !== "" && nick !== device.label && device.label.indexOf(nick) < 0 ? nick : "";
    }

    function pick(): void {
        if (device === null)
            return;
        if (input)
            Audio.setDefaultInput(device);
        else
            Audio.setDefaultOutput(device);
    }

    chosen: isDefault

    onClicked: pick()
    onActivated: pick()
    onAdjusted: direction => pick()

    DiamondMark {
        id: mark

        x: 20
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
        id: title

        x: 46
        y: Math.round((root.detail !== "" ? 17.5 : 27) - implicitHeight / 2)
        width: (tag.visible ? tag.x : root.width - 12) - 12 - x
        role: "value"
        text: root.device !== null ? root.device.label : ""
        color: root.isDefault || root.marked ? Theme.fg : Theme.fg2
        elide: Text.ElideMiddle
    }

    RoleText {
        x: 46
        y: Math.round(40.25 - implicitHeight / 2)
        width: title.width
        visible: root.detail !== ""
        // Jost 13 px: the size of the mockup's second line, one under `note`.
        role: "note"
        font.pixelSize: 13
        text: root.detail
        color: root.marked ? Theme.fg2 : Theme.mutedT
        elide: Text.ElideRight
    }
}
