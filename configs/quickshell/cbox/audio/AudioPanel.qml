pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.panel

// The audio drop-down's content: the output devices and the input devices (the
// real default marked, a click switches), a volume slider for each default, a live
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
FocusScope {
    id: root

    // The drop-down is open: the meter runs and the cursor starts on the output volume.
    property bool opened: false

    readonly property int panelWidth: 540

    implicitWidth: panelWidth
    implicitHeight: header.height + column.implicitHeight + Theme.pad

    // Index into `entries` of the marked line.
    property int cursor: 0

    // The lines the cursor can stand on, in order.
    readonly property var entries: Array.prototype.filter.call(column.children, child => child.isEntry === true && child.visible)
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

    component Heading: Item {
        id: heading

        property alias text: label.text
        property alias note: hint.text

        width: parent ? parent.width : 0
        height: Theme.fontSize + Theme.pad + 2

        PixelText {
            id: label

            anchors.left: parent.left
            anchors.leftMargin: Theme.pad
            anchors.bottom: parent.bottom
            color: Theme.accent
        }

        PixelText {
            id: hint

            anchors.right: parent.right
            anchors.rightMargin: Theme.pad
            anchors.bottom: parent.bottom
            color: Theme.muted
        }
    }

    component Note: PixelText {
        width: parent ? parent.width - 2 * Theme.pad : 0
        x: Theme.pad
        wrapMode: Text.WordWrap
        color: Theme.muted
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
            text: "audio"
            color: Theme.accent
        }

        PixelText {
            anchors.right: parent.right
            anchors.rightMargin: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            text: "up/down line  left/right volume  enter pick  m mute"
            color: Theme.muted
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

        // A fixed width, so the wrapped notes have their height before the panel is laid out.
        x: Theme.pad / 2
        width: root.panelWidth - Theme.pad
        anchors.top: header.bottom

        // ---- output ---------------------------------------------------------------------

        Heading {
            text: "output"
            note: "click to make default"
        }

        Note {
            visible: Audio.outputs.length === 0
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

        Note {
            visible: Audio.wantedOutput !== null
            text: Audio.wantedOutput !== null ? "asked for " + Audio.wantedOutput.label + ", but PipeWire uses another device" : ""
        }

        VolumeEntry {
            id: outputVolume

            visible: Audio.defaultOutput !== null
            role: "output-volume"
            device: Audio.defaultOutput
            title: "volume"
            marked: root.current === outputVolume
            onPointed: root.markEntry(outputVolume)
        }

        Note {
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

        Heading {
            text: "input"
            note: Audio.inputs.length > 0 ? "click to make default" : ""
        }

        Note {
            visible: Audio.inputs.length === 0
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

        Note {
            visible: Audio.wantedInput !== null
            text: Audio.wantedInput !== null ? "asked for " + Audio.wantedInput.label + ", but PipeWire uses another device" : ""
        }

        VolumeEntry {
            id: inputVolume

            visible: Audio.defaultInput !== null
            role: "input-volume"
            device: Audio.defaultInput
            title: "gain"
            marked: root.current === inputVolume
            onPointed: root.markEntry(inputVolume)
        }

        // The live level of the default input. Off the keyboard cursor.
        Item {
            id: levelLine

            visible: Audio.defaultInput !== null
            width: parent.width
            height: Theme.fontSize + 2 * Theme.pad

            PixelText {
                id: levelCaption

                anchors.left: parent.left
                anchors.leftMargin: Theme.pad
                anchors.verticalCenter: parent.verticalCenter
                width: 6 * Theme.fontSize / 2 + Theme.pad
                text: "level"
                color: Theme.fg
            }

            CellBar {
                anchors.left: levelCaption.right
                anchors.leftMargin: Theme.pad
                anchors.verticalCenter: parent.verticalCenter
                cells: 24
                hotCells: 3
                value: root.cellsFor(root.shown)
                live: !Audio.inputMuted
            }

            PixelText {
                anchors.right: parent.right
                anchors.rightMargin: Theme.pad
                anchors.verticalCenter: parent.verticalCenter
                text: Audio.inputMuted ? "muted: reads silence" : (root.cellsFor(root.shown) <= 0 ? "silent" : Math.round(root.decibels(root.shown)) + " dB")
                color: Audio.inputMuted ? Theme.urgent : Theme.muted
            }
        }

        Note {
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

        Item {
            width: 1
            height: Theme.pad / 2
        }
    }
}
