import QtQuick
import qs
import qs.panel

// The volume of one device: a slider and a mute button. Left/Right change the
// volume by 5 %, Enter or Space toggles mute, a click or a drag on the cells sets
// the volume, the wheel nudges it.
AudioEntry {
    id: root

    // An AudioNode (the default output or input).
    property var device: null
    property string title: "volume"

    readonly property real volume: device !== null ? device.volume : 0
    readonly property bool muted: device !== null && device.muted

    function nudge(direction: int): void {
        if (device !== null)
            device.setVolume(Math.max(0, Math.min(1, Math.round(volume * 20 + direction) / 20)));
    }

    onAdjusted: direction => nudge(direction)
    onActivated: if (device !== null) device.toggleMuted()

    PixelText {
        id: caption

        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 6 * Theme.fontSize / 2 + Theme.pad
        text: root.title
        color: root.marked ? Theme.accent : Theme.fg
    }

    VolumeSlider {
        anchors.left: caption.right
        anchors.leftMargin: Theme.pad
        anchors.verticalCenter: parent.verticalCenter
        value: root.volume
        live: !root.muted
        onMoved: value => {
            if (root.device !== null)
                root.device.setVolume(value);
        }
    }

    PixelButton {
        id: muteButton

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        label: "mute"
        toggled: root.muted
        onClicked: if (root.device !== null) root.device.toggleMuted()
    }

    PixelText {
        anchors.right: muteButton.left
        anchors.rightMargin: Theme.pad
        anchors.verticalCenter: parent.verticalCenter
        width: 4 * Theme.fontSize / 2 + Theme.pad
        horizontalAlignment: Text.AlignRight
        text: Math.round(root.volume * 100) + "%"
        color: root.muted ? Theme.muted : Theme.fg
    }
}
