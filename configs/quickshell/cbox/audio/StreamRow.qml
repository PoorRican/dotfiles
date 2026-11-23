import QtQuick
import qs
import qs.deco
import qs.settings

// A settings row for one application's stream: the application, the device the
// stream is on, its own volume (the slider and the number) and its own mute (a
// button that lights while it is on). Left/Right change the volume by 5 %, Enter or
// Space toggles the mute, a click or a drag on the slider sets the volume, the wheel
// over it nudges it. This is the stream's volume, not the device's.
SettingRow {
    id: root

    // An AudioNode: a playback or capture stream.
    property var stream: null

    readonly property bool recording: stream !== null && stream.kind === "capture"
    readonly property real volume: stream !== null ? stream.volume : 0
    readonly property bool muted: stream !== null && stream.muted

    function nudge(direction: int): void {
        if (stream !== null)
            stream.setVolume(Math.max(0, Math.min(1, Math.round(volume * 20 + direction) / 20)));
    }

    // The row is as wide as the page it sits in (SettingRow asks for 440 px).
    width: parent ? parent.width : implicitWidth
    implicitHeight: 72

    onAdjusted: direction => nudge(direction)
    onActivated: if (stream !== null) stream.toggleMuted()

    Item {
        parent: root
        anchors.fill: parent

        // Line 1: who, and where the stream is.
        RoleText {
            id: where

            anchors.right: parent.right
            anchors.rightMargin: 12
            y: Math.round(22 - implicitHeight / 2)
            width: Math.min(implicitWidth, parent.width * 0.5)
            // Jost 13 px: the size of the mockup's second line, one under `note`.
            role: "note"
            font.pixelSize: 13
            text: root.stream === null ? "" : (root.recording ? "from " : "on ") + (root.stream.peer !== null ? root.stream.peer.label : (root.stream.active ? "?" : "no device"))
            color: Theme.mutedT
            elide: Text.ElideMiddle
        }

        RoleText {
            x: 16
            y: Math.round(22 - implicitHeight / 2)
            width: where.x - 16 - x
            role: "value"
            text: root.stream === null ? "" : root.stream.appName + (root.recording ? "  (recording)" : "")
            color: root.marked ? Theme.fg : Theme.fg2
            elide: Text.ElideRight
        }

        // Line 2: volume and mute.
        Button {
            id: muteButton

            anchors.right: parent.right
            anchors.rightMargin: 12
            y: 38
            label: "mute"
            toggled: root.muted
            danger: root.muted
            onClicked: if (root.stream !== null) root.stream.toggleMuted()
        }

        RoleText {
            id: percent

            x: muteButton.x - 12 - width
            y: Math.round(52 - implicitHeight / 2)
            width: 44
            horizontalAlignment: Text.AlignRight
            role: "value"
            text: Math.round(root.volume * 100) + "%"
            color: root.muted ? Theme.mutedT : Theme.accT
        }

        // The track starts at the label's left edge (the thumb overhangs it by 11 px).
        Slider {
            x: 5
            y: 37
            width: Math.max(80, percent.x - 8 - x)
            value: Math.min(1, root.volume)
            stepSize: 0.05
            live: !root.muted
            onMoved: value => {
                if (root.stream !== null)
                    root.stream.setVolume(value);
            }

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => root.nudge(event.angleDelta.y > 0 ? 1 : -1)
            }
        }
    }
}
