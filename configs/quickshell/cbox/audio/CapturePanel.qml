pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.panel

// The capture drop-down's content: the applications that hold a microphone or a
// video source open right now, what each holds, and two facts kept apart from it:
// whether the default microphone is muted (a muted microphone can still be held
// open) and what this list cannot see.
//
// Pure display; Esc closes the drop-down.
FocusScope {
    id: root

    readonly property int panelWidth: 480

    implicitWidth: panelWidth
    implicitHeight: header.height + column.implicitHeight + Theme.pad

    focus: true

    // "microphone" -> "microphone", "camera", "screen share", "video source".
    function whatLabel(what: string): string {
        return what === "screen" ? "screen share" : (what === "video" ? "video source" : what);
    }

    component Fact: PixelText {
        x: Theme.pad
        width: parent ? parent.width - 2 * Theme.pad : 0
        wrapMode: Text.WordWrap
    }

    Rectangle {
        id: header

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Theme.fontSize + 2 * Theme.pad
        color: Theme.bgAlt

        PixelText {
            anchors.left: parent.left
            anchors.leftMargin: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            text: "capture"
            color: Theme.accent
        }

        PixelText {
            anchors.right: parent.right
            anchors.rightMargin: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            text: Audio.holders.length === 0 ? "idle" : Audio.holders.length + " in use"
            color: Audio.holders.length === 0 ? Theme.muted : Theme.urgent
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Theme.border
            color: Theme.edge
        }
    }

    Column {
        id: column

        // A fixed width, so the wrapped text has its height before the panel is laid out.
        x: Theme.pad / 2
        width: root.panelWidth - Theme.pad
        anchors.top: header.bottom
        anchors.topMargin: Theme.pad / 2
        spacing: Theme.pad / 2

        Fact {
            visible: Audio.holders.length === 0
            text: "No application holds a microphone or a video source."
            color: Theme.muted
        }

        Repeater {
            model: Audio.holders

            delegate: Item {
                id: line

                required property var modelData

                width: column.width
                height: Theme.fontSize + 2 * Theme.pad

                Rectangle {
                    anchors.fill: parent
                    color: Theme.bgAlt
                }

                PixelText {
                    id: kind

                    anchors.right: parent.right
                    anchors.rightMargin: Theme.pad
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.whatLabel(line.modelData.what)
                    color: Theme.urgent
                }

                PixelText {
                    id: app

                    anchors.left: parent.left
                    anchors.leftMargin: Theme.pad
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width / 3)
                    text: line.modelData.app
                    color: Theme.fg
                    elide: Text.ElideRight
                }

                PixelText {
                    anchors.left: app.right
                    anchors.leftMargin: Theme.pad
                    anchors.right: kind.left
                    anchors.rightMargin: Theme.pad
                    anchors.verticalCenter: parent.verticalCenter
                    text: line.modelData.from + (line.modelData.what === "microphone" && line.modelData.muted ? "  (muted)" : "")
                    color: Theme.muted
                    elide: Text.ElideMiddle
                }
            }
        }

        // Separate from the list above: the switch of the default microphone.
        Fact {
            visible: Audio.hasInput
            text: Audio.inputMuted
                ? "The default microphone is muted. An application can still hold it open: it hears silence."
                : "The default microphone is live."
            color: Audio.inputMuted ? Theme.fg : Theme.muted
        }

        Fact {
            visible: !Audio.hasInput
            text: "No input device."
            color: Theme.muted
        }

        // What this cannot see.
        Fact {
            text: "Only PipeWire streams are seen here. An application that opens a camera (V4L2) or a sound card (ALSA) device by itself, outside PipeWire, is not listed, and neither is anything that only records what the speakers play."
            color: Theme.muted
        }
    }
}
