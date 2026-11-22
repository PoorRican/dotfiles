import QtQuick
import qs
import qs.panel
import qs.settings

// A settings row for one application's stream: the application, the device the
// stream is on, its own volume and its own mute. Left/Right change the volume by
// 5 %, Enter or Space toggles the mute, a click or a drag on the cells sets the
// volume. This is the stream's volume, not the device's.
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

    implicitHeight: 2 * Theme.fontSize + 2 * Theme.pad + 6

    onAdjusted: direction => nudge(direction)
    onActivated: if (stream !== null) stream.toggleMuted()

    Item {
        parent: root
        anchors.fill: parent
        anchors.leftMargin: Theme.pad
        anchors.rightMargin: Theme.pad

        // Line 1: who, and where the stream is.
        PixelText {
            id: where

            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: Theme.pad / 2 + 1
            width: Math.min(implicitWidth, parent.width * 0.55)
            text: root.stream === null ? "" : (root.recording ? "from " : "on ") + (root.stream.peer !== null ? root.stream.peer.label : (root.stream.active ? "?" : "no device"))
            color: Theme.muted
            elide: Text.ElideMiddle
        }

        PixelText {
            anchors.left: parent.left
            anchors.right: where.left
            anchors.rightMargin: Theme.pad
            anchors.top: parent.top
            anchors.topMargin: Theme.pad / 2 + 1
            text: root.stream === null ? "" : root.stream.appName + (root.recording ? "  (recording)" : "")
            color: root.marked ? Theme.accent : Theme.fg
            elide: Text.ElideRight
        }

        // Line 2: volume and mute.
        VolumeSlider {
            id: slider

            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Theme.pad / 2 + 1
            value: root.volume
            live: !root.muted
            onMoved: value => {
                if (root.stream !== null)
                    root.stream.setVolume(value);
            }
        }

        PixelText {
            id: percent

            anchors.left: slider.right
            anchors.leftMargin: Theme.pad
            anchors.verticalCenter: slider.verticalCenter
            width: 4 * Theme.fontSize / 2 + Theme.pad
            horizontalAlignment: Text.AlignRight
            text: Math.round(root.volume * 100) + "%"
            color: root.muted ? Theme.muted : Theme.fg
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: slider.verticalCenter
            spacing: Theme.pad

            PixelText {
                text: root.muted ? "muted" : "mute"
                color: root.muted ? Theme.urgent : Theme.muted
            }

            Rectangle {
                width: Theme.fontSize + 2
                height: Theme.fontSize + 2
                color: root.muted ? Theme.urgent : "transparent"
                border.width: Theme.border
                border.color: root.muted ? Theme.urgent : Theme.edge

                PixelText {
                    anchors.centerIn: parent
                    visible: root.muted
                    text: "x"
                    color: Theme.bg
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (root.stream !== null) root.stream.toggleMuted()
                }
            }
        }
    }
}
