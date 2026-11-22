pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import qs
import qs.bar

// Drift, as Waybar's custom/drift showed it. Not a reimplementation: it runs the
// same status script (Config.driftStatusBin, bin/waybar-drift) once a second and
// shows what it prints,
//
//   { "text": "<glyph>", "class": "recording" | "paused" | "unavailable", "tooltip": "..." }
//
// (`class` may also be a list). A click runs `drift toggle`, a right click
// `drift note` (Config.driftBin), and the script is run again as soon as the
// click's command finished (Waybar's exec-on-event). Nothing printed, or output
// that is not JSON, hides the item, as it hid the Waybar module.
//
//   recording    urgent colour (Waybar: red; here the palette's urgent)
//   paused, unavailable   muted
BarItem {
    id: root

    property var classes: []
    property string status: ""

    visible: text !== ""
    tooltip: status
    textColor: classes.indexOf("recording") >= 0 ? Theme.urgent
        : classes.indexOf("paused") >= 0 || classes.indexOf("unavailable") >= 0 ? Theme.muted
        : Theme.fg

    // The script's output; "" or garbage clears the item.
    function apply(output: string): void {
        let parsed = null;
        try {
            parsed = JSON.parse(output);
        } catch (e) {
            parsed = null;
        }
        if (parsed === null || typeof parsed !== "object" || typeof parsed.text !== "string") {
            text = "";
            classes = [];
            status = "";
            return;
        }
        text = parsed.text;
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
