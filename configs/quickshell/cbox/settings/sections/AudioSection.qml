import QtQuick
import Quickshell
import qs
import qs.audio
import qs.settings

// Audio: which device new streams go to, and the volume and mute of each
// running application. Every row acts on PipeWire at once. Output volume and the
// microphone live in the bar item and its drop-down.
//
// Changing the default does not move a stream that was pinned to another device;
// the audio drop-down lists those and moves them.
SettingsSection {
    title: "audio"

    SettingNote {
        text: "Default output: where new streams play. Running streams that follow the default move with it."
    }

    Repeater {
        model: ScriptModel {
            values: Audio.outputs
        }

        delegate: DeviceRow {
            id: outputRow

            required property var modelData

            device: outputRow.modelData
        }
    }

    SettingNote {
        visible: Audio.outputs.length === 0
        text: "No output device."
    }

    SettingNote {
        text: "Default input: the microphone new streams record from."
    }

    Repeater {
        model: ScriptModel {
            values: Audio.inputs
        }

        delegate: DeviceRow {
            id: inputRow

            required property var modelData

            device: inputRow.modelData
            input: true
        }
    }

    SettingNote {
        visible: Audio.inputs.length === 0
        text: "No input device."
    }

    SettingNote {
        text: "Applications: the volume and mute of each running stream."
    }

    Repeater {
        model: ScriptModel {
            values: Audio.volumeStreams
        }

        delegate: StreamRow {
            id: streamRow

            required property var modelData

            stream: streamRow.modelData
        }
    }

    SettingNote {
        visible: Audio.volumeStreams.length === 0
        text: "No application is playing or recording."
    }
}
