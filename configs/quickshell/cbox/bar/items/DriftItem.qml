pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import qs
import qs.bar
import qs.deco

// Drift's recording state, an eye and nothing else. Not a reimplementation: it runs
// the status script (Config.driftStatusBin, bin/drift-status) once a second and
// shows what it prints,
//
//   { "text": "<glyph>", "class": "recording" | "paused" | "unavailable", "tooltip": "..." }
//
// (`class` may also be a list). A click runs `drift toggle`, a right click
// `drift note` (Config.driftBin), and the script is run again as soon as the
// click's command finished. Nothing printed, or output that is not JSON, hides
// the item.
//
// The eye is coloured by state, and each state has its own shape as well as its own
// colour, so the three read apart at a glance:
//
//   recording    the open eye in the urgent colour: it is on the air
//   paused       the open eye in plain secondary text, no colour: Drift is there and
//                not recording
//   unavailable  the eye struck through, in the quiet text colour: there is no Drift to
//                ask (the tray item is missing); the glyph is the script's own for the
//                other two
BarItem {
    id: root

    property var classes: []
    property string status: ""
    // The glyph the script printed ("" hides the item).
    property string glyph: ""

    readonly property string state: classes.indexOf("recording") >= 0 ? "recording"
        : classes.indexOf("paused") >= 0 ? "paused"
        : classes.indexOf("unavailable") >= 0 ? "unavailable"
        : "other"

    visible: glyph !== ""
    tooltip: status

    // The script's output; "" or garbage clears the item.
    function apply(output: string): void {
        let parsed = null;
        try {
            parsed = JSON.parse(output);
        } catch (e) {
            parsed = null;
        }
        if (parsed === null || typeof parsed !== "object" || typeof parsed.text !== "string") {
            glyph = "";
            classes = [];
            status = "";
            return;
        }
        glyph = parsed.text;
        classes = Array.isArray(parsed.class) ? parsed.class : (typeof parsed.class === "string" && parsed.class !== "" ? [parsed.class] : []);
        status = typeof parsed.tooltip === "string" ? parsed.tooltip : "";
    }

    function refresh(): void {
        if (!poll.running)
            poll.running = true;
    }

    onClicked: event => act("toggle")
    onRightClicked: event => act("note")

    function act(verb: string): void {
        if (command.running)
            return;
        command.command = [Config.driftBin, verb];
        command.running = true;
    }

    RecordingEye {
        anchors.verticalCenter: parent.verticalCenter
        state: root.state
        eye: root.glyph
    }

    Process {
        id: poll

        command: [Config.driftStatusBin]
        stdout: StdioCollector {
            onStreamFinished: root.apply(text)
        }
        // A script that fails prints nothing worth showing.
        onExited: code => {
            if (code !== 0)
                root.apply("");
        }
    }

    Process {
        id: command

        onExited: root.refresh()
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
