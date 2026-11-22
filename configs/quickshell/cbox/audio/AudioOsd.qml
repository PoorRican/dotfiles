pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.crt
import qs.dropdown
import qs.panel

// The on-screen display: a brief box above the bottom edge of the screen that
// shows the new state when the default output's volume or mute, or the default
// input's mute, changes. The volume keys of the keyboard run `wpctl`, which
// changes PipeWire and nothing else, so this is how those presses are seen.
//
// The trigger rule (Audio.adjusted):
//   - shown for a change on the device that was already the default: a switch of
//     the default device, and the first reading of one, are not changes;
//   - not shown while the audio drop-down is open (it shows the state itself),
//     nor for the half second after it closed (the last slider step may still be
//     on its way back from PipeWire). Any other open drop-down does not matter.
//
// The window takes no keyboard focus and no pointer events (empty input mask):
// it never gets in the way of the application below. It warms up when shown and
// ghosts out when it times out, like every surface (CrtSurface).
PanelWindow {
    id: root

    // How long it stays after the last change, in ms.
    property int holdMs: 1400

    // What is on show: "output" or "input".
    property string what: "output"

    // On screen now (not counting the ghost).
    property bool shown: false

    readonly property bool dropDownOpen: DropDowns.current === "audio"

    property real _quietUntil: 0

    function trigger(kind: string): void {
        if (dropDownOpen || Date.now() < _quietUntil)
            return;
        what = kind;
        shown = true;
        hold.restart();
    }

    onDropDownOpenChanged: {
        if (dropDownOpen) {
            shown = false;
            hold.stop();
        } else {
            _quietUntil = Date.now() + 500;
        }
    }

    Connections {
        target: Audio

        function onAdjusted(kind: string): void {
            root.trigger(kind);
        }
    }

    Timer {
        id: hold

        interval: root.holdMs
        onTriggered: root.shown = false
    }

    screen: Desktop.screen
    visible: shown || crt.alive
    anchors {
        bottom: true
    }
    margins {
        bottom: Desktop.screen !== null ? Math.round(Desktop.screen.height / 10) : 100
    }
    implicitWidth: 460
    implicitHeight: 60
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    // An empty input region: every pointer event goes through to what is below.
    mask: Region {}

    WlrLayershell.namespace: "cbox-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    // Never takes the keyboard.
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    CrtSurface {
        id: crt

        anchors.fill: parent
        shown: root.shown
        grid: true

        readonly property bool isOutput: root.what === "output"
        readonly property bool muted: isOutput ? Audio.outputMuted : Audio.inputMuted

        Rectangle {
            anchors.fill: parent
            color: Theme.bg
            border.width: Theme.border
            border.color: crt.muted ? Theme.urgent : Theme.accentDim
        }

        Row {
            anchors.centerIn: parent
            spacing: Theme.pad * 2

            PixelText {
                anchors.verticalCenter: parent.verticalCenter
                width: 100
                font.pixelSize: 20
                text: crt.isOutput ? "VOLUME" : "MIC"
                color: crt.muted ? Theme.urgent : Theme.accent
            }

            // Output: the level. Input: only the switch, so nothing to fill.
            CellBar {
                anchors.verticalCenter: parent.verticalCenter
                visible: crt.isOutput
                height: 20
                value: Audio.outputVolume
                live: !Audio.outputMuted
            }

            PixelText {
                anchors.verticalCenter: parent.verticalCenter
                width: crt.isOutput ? 80 : 300
                font.pixelSize: 20
                horizontalAlignment: crt.isOutput ? Text.AlignRight : Text.AlignLeft
                text: crt.muted ? "MUTED" : (crt.isOutput ? Math.round(Audio.outputVolume * 100) + "%" : "LIVE")
                color: crt.muted ? Theme.urgent : Theme.fg
            }
        }
    }
}
