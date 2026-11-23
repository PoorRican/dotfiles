pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.audio
import qs.bar
import qs.dropdown
import qs.deco

// The default output's volume and the default microphone's state in one item, two
// glyphs and a number:
//
//   <speaker> 34%        output volume; struck through and quiet while muted; "--" and
//                        quiet while there is no output device
//   <mic>                the microphone: the plain glyph while it is live; the glyph
//                        struck through in urgent on an urgent-tinted cell while it is
//                        muted; the struck glyph, quiet and alone, when there is no
//                        input device at all
//
// A muted microphone is a thing the user did; a missing one is a fact. So the first is a
// cell (the shape the urgent workspace and the error agent also use) and the second
// has no cell and no colour.
//
// Scroll over it changes the output volume (5 % a notch), right click toggles the
// output mute, middle click toggles the microphone mute, left click opens the audio
// drop-down (IPC name `audio`): devices, volumes, the live input level, and the
// streams still on a non-default device. The speaker's part keeps the underline while
// the drop-down is open; each part has its own hover plate. The on-screen display for
// changes made elsewhere (the keyboard's volume keys) is declared here too.
//
// Whether an application is recording is not shown here: see CaptureItem.
BarItem {
    id: root

    readonly property string micState: !Audio.hasInput ? "none" : (Audio.inputMuted ? "muted" : "live")

    // The pointer is on the microphone's part.
    readonly property bool overMic: hovered && pointerX >= micPart.x - 5

    plate: false
    padding: 0

    tooltip: {
        const out = Audio.hasOutput
            ? "output: " + Audio.defaultOutput.label + "  " + (Audio.outputMuted ? "muted" : Math.round(Audio.outputVolume * 100) + "%")
            : "no output device";
        const mic = Audio.hasInput
            ? "microphone: " + Audio.defaultInput.label + "  " + micState
            : "no input device";
        return out + "\n" + mic + "\nscroll: volume   right click: mute\nmiddle click: mute microphone";
    }

    // Wheel units not yet spent: a notch is 120; a touchpad sends small ones.
    property real _wheel: 0

    onWheeled: wheel => {
        _wheel += wheel.angleDelta.y;
        while (Math.abs(_wheel) >= 120) {
            const up = _wheel > 0;
            Audio.stepOutputVolume(up ? 0.05 : -0.05);
            _wheel += up ? -120 : 120;
        }
    }
    onRightClicked: Audio.toggleOutputMute()
    onMiddleClicked: Audio.toggleInputMute()

    Row {
        spacing: Theme.pad + 2

        // ---- the speaker and the percentage ---------------------------------------------
        Item {
            id: speakerPart

            width: 12 + speaker.implicitWidth + 12
            height: Theme.barHeight

            BarPlate {
                anchors.fill: parent
                hovered: root.hovered && !root.overMic
                active: root.active
            }

            SpeakerMark {
                id: speaker

                x: 12
                anchors.verticalCenter: parent.verticalCenter
                hasOutput: Audio.hasOutput
                muted: Audio.outputMuted
                volume: Audio.outputVolume
            }
        }

        // ---- the microphone -----------------------------------------------------------------
        Item {
            id: micPart

            width: 12 + 16 + 12
            height: Theme.barHeight

            BarPlate {
                anchors.fill: parent
                hovered: root.overMic
            }

            MicMark {
                anchors.centerIn: parent
                state: root.micState
                hot: root.overMic
            }
        }
    }

    dropDown: DropDown {
        id: panel

        name: "audio"
        implicitWidth: content.implicitWidth
        implicitHeight: content.implicitHeight
        focusItem: content

        AudioPanel {
            id: content

            anchors.fill: parent
            opened: panel.opened
        }
    }

    AudioOsd {}
}
