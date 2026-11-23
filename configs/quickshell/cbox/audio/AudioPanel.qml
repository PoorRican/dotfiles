pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.deco

// The audio drop-down's content: the output devices and the input devices (the
// real default marked, a click switches), a volume line for each default, a live
// input level meter, and the applications still running on a device that is not
// the default, each with a button that moves it.
//
// Changing the default device and moving a running stream are two things. A new
// default takes the streams that follow the default; a stream that was pinned to
// another device stays where it is. Those are listed under the device list as
// "still on" and are moved one by one.
//
// The level meter records from the default input only while `opened`.
//
// Keys: Up/Down (k/j) move the cursor, Left/Right (h/l) change the volume on a
// volume line, Enter or Space picks a device, toggles mute on a volume line,
// moves a stream; m toggles the output mute, Shift+M the microphone mute. Esc is
// handled by the drop-down.
//
// The content of a drop-down: it draws no background and no frame (the drop-down's
// glass sheet is behind it), pads itself 26 px at the sides (14 px to the plates of
// the lines, 12 more to their text), 18 px at the top and 26 px at the bottom, and
// lays out in the 440 px it asks for.
FocusScope {
    id: root

    // The drop-down is open: the meter runs and the cursor starts on the output volume.
    property bool opened: false

    readonly property int panelWidth: 440

    implicitWidth: panelWidth
    implicitHeight: column.y + column.implicitHeight + 26

    // Index into `entries` of the marked line.
    property int cursor: 0

    // The lines the cursor can stand on, top to bottom. Sorted by position: a line that
    // appears later (a stream that starts, a device that is plugged in) is a child
    // of the column in order of creation, not in order of place.
    readonly property var entries: Array.prototype.filter.call(column.children, child => child.isEntry === true && child.visible).sort((a, b) => a.y - b.y)
    readonly property var current: entries.length > 0 ? entries[Math.min(cursor, entries.length - 1)] : null

    function move(delta: int): void {
        if (entries.length > 0)
            cursor = Math.max(0, Math.min(entries.length - 1, cursor + delta));
    }

    function markEntry(entry: Item): void {
        const index = entries.indexOf(entry);
        if (index >= 0)
            cursor = index;
    }

    onOpenedChanged: {
        if (opened) {
            shown = 0;
            Qt.callLater(() => {
                const index = root.entries.findIndex(entry => entry.role === "output-volume");
                root.cursor = Math.max(0, index);
            });
        }
    }

    Keys.onPressed: event => {
        const entry = current;
        event.accepted = true;
        switch (event.key) {
        case Qt.Key_Up:
        case Qt.Key_K:
            move(-1);
            break;
        case Qt.Key_Down:
        case Qt.Key_J:
            move(1);
            break;
        case Qt.Key_Home:
            cursor = 0;
            break;
        case Qt.Key_End:
            cursor = Math.max(0, entries.length - 1);
            break;
        case Qt.Key_Left:
        case Qt.Key_H:
            if (entry !== null)
                entry.adjusted(-1);
            break;
        case Qt.Key_Right:
        case Qt.Key_L:
            if (entry !== null)
                entry.adjusted(1);
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            if (entry !== null)
                entry.activated();
            break;
        case Qt.Key_M:
            if (event.modifiers & Qt.ShiftModifier)
                Audio.toggleInputMute();
            else
                Audio.toggleOutputMute();
            break;
        default:
            event.accepted = false;
        }
    }

    // ---- level meter ----------------------------------------------------------------------

    // The measured level with a short hold, so a flicker of peaks reads as a level.
    // On InputMeter's scale: the cube root of the amplitude, like every PipeWire
    // volume Quickshell reports.
    property real shown: 0

    // Level in dB below full scale: 20 log10 of the amplitude = 60 log10 of `level`.
    function decibels(level: real): real {
        return 60 * Math.log(level) / Math.LN10;
    }

    // Cells of the meter, a 60 dB range: nothing at -60 dB, all at 0 dB.
    function cellsFor(level: real): real {
        return level <= 0 ? 0 : Math.max(0, Math.min(1, 1 + decibels(level) / 60));
    }

    InputMeter {
        id: meter

        node: Audio.defaultInput !== null ? Audio.defaultInput.node : null
        enabled: root.opened && Audio.defaultInput !== null
    }

    Timer {
        interval: 50
        repeat: true
        running: root.opened && Audio.defaultInput !== null
        onTriggered: root.shown = Math.max(meter.level, root.shown * 0.8)
    }

    // ---- layout ----------------------------------------------------------------------------

    component Gap: Item {
        width: 1
    }

    Column {
        id: column

        x: 14
        y: 18
        width: root.panelWidth - 28

        // ---- output ---------------------------------------------------------------------

        PanelCaption {
            text: "output"
        }

        PanelEmpty {
            visible: Audio.outputs.length === 0
            glyph: "\uf026"
            text: "No output device"
        }

        Repeater {
            model: ScriptModel {
                values: Audio.outputs
            }

            delegate: DeviceEntry {
                id: outputEntry

                required property var modelData

                device: outputEntry.modelData
                marked: root.current === outputEntry
                onPointed: root.markEntry(outputEntry)
            }
        }

        PanelNote {
            visible: Audio.wantedOutput !== null
            text: Audio.wantedOutput !== null ? "asked for " + Audio.wantedOutput.label + ", but PipeWire uses another device" : ""
            color: Theme.urgT
        }

        PanelRule {
            visible: Audio.defaultOutput !== null
        }

        VolumeEntry {
            id: outputVolume

            visible: Audio.defaultOutput !== null
            role: "output-volume"
            device: Audio.defaultOutput
            marked: root.current === outputVolume
            onPointed: root.markEntry(outputVolume)
        }

        Gap {
            visible: Audio.strayPlayback.length > 0
            height: 8
        }

        PanelNote {
            visible: Audio.strayPlayback.length > 0
            text: "Still on another output (changing the default does not move running streams):"
        }

        Repeater {
            model: ScriptModel {
                values: Audio.strayPlayback
            }

            delegate: StrayEntry {
                id: strayOutput

                required property var modelData

                stream: strayOutput.modelData
                target: Audio.defaultOutput
                marked: root.current === strayOutput
                onPointed: root.markEntry(strayOutput)
            }
        }

        // ---- input ----------------------------------------------------------------------

        Gap {
            height: Audio.outputs.length === 0 ? 24 : 14
        }

        PanelCaption {
            text: "input"
        }

        PanelEmpty {
            visible: Audio.inputs.length === 0
            glyph: "\uf131"
            text: "No input device"
        }

        Repeater {
            model: ScriptModel {
                values: Audio.inputs
            }

            delegate: DeviceEntry {
                id: inputEntry

                required property var modelData

                device: inputEntry.modelData
                input: true
                marked: root.current === inputEntry
                onPointed: root.markEntry(inputEntry)
            }
        }

        PanelNote {
            visible: Audio.wantedInput !== null
            text: Audio.wantedInput !== null ? "asked for " + Audio.wantedInput.label + ", but PipeWire uses another device" : ""
            color: Theme.urgT
        }

        PanelRule {
            visible: Audio.defaultInput !== null
        }

        VolumeEntry {
            id: inputVolume

            visible: Audio.defaultInput !== null
            role: "input-volume"
            device: Audio.defaultInput
            input: true
            marked: root.current === inputVolume
            onPointed: root.markEntry(inputVolume)
        }

        // The live level of the default input, under the slider's track. Off the
        // keyboard cursor. Muted, the microphone reads silence: the gauge stays, dim
        // and shorter, and the sentence stands beside it.
        Item {
            id: levelLine

            visible: Audio.defaultInput !== null
            width: parent.width
            height: 28

            CellBar {
                id: gauge

                x: 72
                anchors.verticalCenter: parent.verticalCenter
                cells: Audio.inputMuted ? 20 : 45
                hotCells: Audio.inputMuted ? 0 : 5
                value: root.cellsFor(root.shown)
                live: !Audio.inputMuted
            }

            RoleText {
                x: gauge.x + gauge.width + 14
                anchors.verticalCenter: parent.verticalCenter
                visible: Audio.inputMuted
                role: "note"
                font.pixelSize: 13
                text: "muted: reads silence"
                color: Theme.mutedT
            }

            RoleText {
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                visible: !Audio.inputMuted
                role: "note"
                font.pixelSize: 13
                text: root.cellsFor(root.shown) <= 0 ? "silent" : Math.round(root.decibels(root.shown)) + " dB"
                color: Theme.mutedT
            }
        }

        Gap {
            visible: Audio.strayCapture.length > 0
            height: 8
        }

        PanelNote {
            visible: Audio.strayCapture.length > 0
            text: "Still on another input (changing the default does not move running streams):"
        }

        Repeater {
            model: ScriptModel {
                values: Audio.strayCapture
            }

            delegate: StrayEntry {
                id: strayInput

                required property var modelData

                stream: strayInput.modelData
                target: Audio.defaultInput
                marked: root.current === strayInput
                onPointed: root.markEntry(strayInput)
            }
        }
    }
}
