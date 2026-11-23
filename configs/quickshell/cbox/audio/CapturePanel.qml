pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.deco

// The capture drop-down's content: the applications that hold a microphone or a
// video source open right now, what each holds, and two facts kept apart from it:
// whether the default microphone is muted (a muted microphone can still be held
// open) and what this list cannot see.
//
// Pure display; Esc closes the drop-down.
//
// The content of a drop-down: it draws no background and no frame (the drop-down's
// glass sheet is behind it), pads itself like the audio drop-down (14 px to the
// lines, 12 more to their text, 18 px at the top and 26 px at the bottom) and lays
// out in the 440 px it asks for.
FocusScope {
    id: root

    readonly property int panelWidth: 440

    implicitWidth: panelWidth
    implicitHeight: column.y + column.implicitHeight + 26

    focus: true

    // "microphone" -> "microphone", "camera", "screen share", "video source".
    function whatLabel(what: string): string {
        return what === "screen" ? "screen share" : (what === "video" ? "video source" : what);
    }

    Column {
        id: column

        x: 14
        y: 18
        width: root.panelWidth - 28

        // The state is the caption's aside: how many applications hold a source.
        PanelCaption {
            text: "capture"
            aside: Audio.holders.length === 0 ? "idle" : Audio.holders.length + " in use"
            asideColor: Audio.holders.length === 0 ? Theme.mutedT : Theme.urgT
        }

        PanelEmpty {
            visible: Audio.holders.length === 0
            glyph: "\uf070"
            text: "No application holds a microphone or a video source."
        }

        // One line per application and source it holds: a solid urgent diamond (it is
        // live now), the application, what it holds in the urgent tone, and the source
        // it reads from (elided in the middle), with "(muted)" when that source is muted.
        Repeater {
            model: Audio.holders

            delegate: Item {
                id: line

                required property var modelData

                readonly property bool muted: line.modelData.what === "microphone" && line.modelData.muted

                width: column.width
                height: 56

                DiamondMark {
                    x: 20
                    anchors.verticalCenter: parent.verticalCenter
                    kind: "solid"
                    color: Theme.urgent
                    size: 10
                }

                RoleText {
                    id: kind

                    anchors.right: parent.right
                    // The tracking after the last glyph is empty: pull the ink to the margin.
                    anchors.rightMargin: 12 - tracking
                    y: Math.round(17.5 - implicitHeight / 2)
                    role: "caption"
                    text: root.whatLabel(line.modelData.what)
                    color: Theme.urgT
                }

                RoleText {
                    x: 46
                    y: Math.round(17.5 - implicitHeight / 2)
                    width: kind.x - 16 - x
                    role: "value"
                    text: line.modelData.app
                    color: Theme.fg
                    elide: Text.ElideRight
                }

                RoleText {
                    id: mutedTag

                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    y: Math.round(40.25 - implicitHeight / 2)
                    visible: line.muted
                    // Jost 13 px: the size of the mockup's second line, one under `note`.
                    role: "note"
                    font.pixelSize: 13
                    text: "(muted)"
                    color: Theme.mutedT
                }

                RoleText {
                    x: 46
                    y: Math.round(40.25 - implicitHeight / 2)
                    width: (line.muted ? mutedTag.x : line.width - 12) - 12 - x
                    role: "note"
                    font.pixelSize: 13
                    text: line.modelData.from
                    color: Theme.mutedT
                    elide: Text.ElideMiddle
                }
            }
        }

        PanelRule {}

        // Separate from the list above: the switch of the default microphone.
        PanelNote {
            visible: Audio.hasInput
            text: Audio.inputMuted
                ? "The default microphone is muted. An application can still hold it open: it hears silence."
                : "The default microphone is live."
            color: Audio.inputMuted ? Theme.fg2 : Theme.mutedT
        }

        PanelNote {
            visible: !Audio.hasInput
            text: "No input device."
        }

        // What this cannot see.
        PanelNote {
            text: "Only PipeWire streams are seen here. An application that opens a camera (V4L2) or a sound card (ALSA) device by itself, outside PipeWire, is not listed, and neither is anything that only records what the speakers play."
        }
    }
}
