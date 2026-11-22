pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.audio
import qs.bar
import qs.dropdown
import qs.panel

// The default output's volume and the default microphone's state in one item:
//
//   <speaker> 34%        output volume, or "muted"
//   <mic> live           the microphone is on
//   <mic> muted          muted (urgent colour)
//   <mic> none           there is no input device (dim)
//
// Scroll over it changes the output volume (5 % a notch), right click toggles the
// output mute, middle click toggles the microphone mute, left click opens the audio
// drop-down (IPC name `audio`): devices, volumes, the live input level, and the
// streams still on a non-default device. The on-screen display for changes made
// elsewhere (the keyboard's volume keys) is declared here too.
//
// Whether an application is recording is not shown here: see CaptureItem.
BarItem {
    id: root

    readonly property string micState: !Audio.hasInput ? "none" : (Audio.inputMuted ? "muted" : "live")

    // The two parts of the label, glyph included.
    readonly property string outputText: !Audio.hasOutput ? "\uf026 --"
        : Audio.outputMuted ? "\uf026 muted"
        : (Audio.outputVolume < 0.5 ? "\uf027 " : "\uf028 ") + Math.round(Audio.outputVolume * 100) + "%"
    readonly property string micText: micState === "muted" ? "\uf131 muted" : (micState === "live" ? "\uf130 live" : "\uf130 none")

    // Dim: for the things that are off or absent.
    readonly property color dim: root.active ? Theme.bg : (root.hovered ? Theme.accent : Theme.muted)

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
        height: Theme.fontSize + 4
        spacing: Theme.pad

        PixelText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.outputText
            color: !Audio.hasOutput || Audio.outputMuted ? root.dim : root.tone
        }

        PixelText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.micText
            color: root.micState === "muted" ? (root.active ? Theme.bg : Theme.urgent) : (root.micState === "none" ? root.dim : root.tone)
        }
    }

    dropDown: DropDown {
        id: panel

        name: "audio"
        align: Qt.AlignRight
        implicitWidth: content.implicitWidth + 2 * Theme.border
        implicitHeight: content.implicitHeight + 2 * Theme.border
        focusItem: content

        AudioPanel {
            id: content

            anchors.fill: parent
            opened: panel.opened
        }
    }

    AudioOsd {}
}
