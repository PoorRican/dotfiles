import QtQuick
import Quickshell
import Quickshell.Io

// The Hermes profiles that exist on this machine: what the settings offer as
// agents. Which ones there are is Hermes knowledge, so it is found here, by
// hermes/list-profiles, and handed to agent/Agents.qml in the neutral shape
// [{ id, label, adapter }].
QtObject {
    id: root

    // Empty until the first scan has finished.
    property var profiles: []

    // A scan is running.
    readonly property bool scanning: scan.running

    // True once a scan has finished, so an empty list can be told from "not yet".
    property bool scanned: false

    // Looks again; the answer arrives by reassigning `profiles`.
    function refresh(): void {
        if (scan.running) {
            again = true;
            return;
        }
        scan.running = true;
    }

    property bool again: false

    function found(text: string): void {
        const names = text.split("\n").map(line => line.trim()).filter(line => line !== "");
        root.profiles = names.map(name => ({ id: name, label: name, adapter: "hermes" }));
        scanned = true;
    }

    property Process scan: Process {
        command: ["bash", Quickshell.shellPath("hermes/list-profiles")]
        stdout: StdioCollector {
            onStreamFinished: root.found(text)
        }
        stderr: SplitParser {
            onRead: line => console.warn("hermes profiles: " + line)
        }
        onExited: (code, status) => {
            if (code !== 0)
                console.warn("hermes profiles: the scan exited with code " + code);
            if (root.again) {
                root.again = false;
                Qt.callLater(root.refresh);
            }
        }
    }
}
