pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.crt
import qs.dropdown
import qs.deco

// The on-screen display: a small piece of glass above the bottom edge of the screen
// that shows the new state when the default output's volume or mute, or the default
// input's mute, changes. The volume keys of the keyboard run `wpctl`, which changes
// PipeWire and nothing else, so this is how those presses are seen.
//
// The trigger rule (Audio.adjusted):
//   - shown for a change on the device that was already the default: a switch of
//     the default device, and the first reading of one, are not changes;
//   - not shown while the audio drop-down is open (it shows the state itself),
//     nor for the half second after it closed (the last slider step may still be
//     on its way back from PipeWire). Any other open drop-down does not matter.
//
// A popup of its own: a glass sheet (elevation 3, the 16 px cut, the secondary line
// lit on its left edge; urgent while muted) inside a window that is larger than the
// sheet by the room its shadow needs and fully transparent outside it. It rises
// 10 px while it fades in (Theme.durBase) and sinks while it fades out, faster
// (Theme.durFast). The window stays mapped until that exit has run.
//
// The window takes no keyboard focus and no pointer events (empty input mask):
// it never gets in the way of the application below. Inside the CRT wrapper like
// every surface (the stepped warm-up and ghost only run with the CRT look on).
PanelWindow {
    id: root

    // How long it stays after the last change, in ms.
    property int holdMs: 1400

    // What is on show: "output" or "input".
    property string what: "output"

    // On screen now (not counting the exit animation).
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

    // How far the sheet has come in, 0..1: eased in over durBase, out over durFast.
    property real reveal: root.shown ? 1 : 0

    Behavior on reveal {
        NumberAnimation {
            duration: root.shown ? Theme.durBase : Theme.durFast
            easing.type: Theme.easeOut
        }
    }

    // The sheet is on screen or still leaving it.
    readonly property bool present: root.shown || root.reveal > 0

    readonly property bool isOutput: root.what === "output"
    readonly property bool muted: root.isOutput ? Audio.outputMuted : Audio.inputMuted

    screen: Desktop.screen
    visible: present || crt.alive
    anchors {
        bottom: true
    }
    margins {
        // The sheet's own bottom edge stays a tenth of the screen above the screen's.
        bottom: (Desktop.screen !== null ? Math.round(Desktop.screen.height / 10) : 100) - Math.round(sheet.marginBottom)
    }
    implicitWidth: Math.ceil(sheet.width + sheet.marginLeft + sheet.marginRight)
    implicitHeight: Math.ceil(sheet.height + sheet.marginTop + sheet.marginBottom)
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
        shown: root.present
        grid: true

        GlassSheet {
            id: sheet

            x: Math.round(marginLeft)
            y: Math.round(marginTop) + Math.round((1 - root.reveal) * 10)
            width: 340
            height: 60
            opacity: root.reveal
            elevation: 3
            frame: "secondary"
            lit: "left"
            lineColor: root.muted ? Theme.urgent : Theme.edge
            litColor: root.muted ? Theme.urgT : Theme.lit

            // Output: speaker, the level as a bare slider track, the number (or MUTED).
            // Input: microphone, MIC, the switch (LIVE or MUTED).
            Icon {
                x: 22
                anchors.verticalCenter: parent.verticalCenter
                glyph: root.isOutput
                    ? (root.muted ? "\uf026" : (Audio.outputVolume < 0.5 ? "\uf027" : "\uf028"))
                    : (root.muted ? "\uf131" : "\uf130")
                size: 22
                color: root.muted ? Theme.urgT : Theme.accT
            }

            Item {
                id: track

                x: 64
                anchors.verticalCenter: parent.verticalCenter
                width: 178
                height: 30
                visible: root.isOutput

                Rectangle {
                    y: 14
                    width: parent.width
                    height: 1
                    color: Theme.edge
                }

                Rectangle {
                    y: 12
                    width: Math.round(Math.min(1, Audio.outputVolume) * track.width)
                    height: 4
                    color: root.muted ? Theme.accentDim : Theme.accent

                    Behavior on width {
                        NumberAnimation {
                            duration: Theme.durFast
                            easing.type: Theme.easeOut
                        }
                    }
                }
            }

            RoleText {
                x: 64
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.isOutput
                role: "label"
                text: "mic"
                color: Theme.fg2
            }

            RoleText {
                anchors.right: parent.right
                anchors.rightMargin: 22
                anchors.verticalCenter: parent.verticalCenter
                visible: root.isOutput && !root.muted
                role: "value"
                text: Math.round(Audio.outputVolume * 100) + "%"
                color: Theme.accT
            }

            RoleText {
                anchors.right: parent.right
                // The tracking after the last glyph is empty: pull the ink to the margin.
                anchors.rightMargin: 22 - tracking
                anchors.verticalCenter: parent.verticalCenter
                visible: root.muted || !root.isOutput
                role: "label"
                text: root.muted ? "muted" : "live"
                color: root.muted ? Theme.urgT : Theme.accT
            }
        }
    }
}
