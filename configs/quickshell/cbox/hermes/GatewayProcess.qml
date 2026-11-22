import QtQuick
import Quickshell
import Quickshell.Io

// Carries the gateway protocol over the stdio of one gateway process. This is
// the only thing in the adapter that knows the transport: it delivers each line
// the process prints as `frame(text)`, takes frames to send in `send(text)`,
// logs what it prints on stderr, and reports `closed(exitCode)` once when the
// process is gone. A WebSocket carrier would offer the same members.
//
// The command is hermes/launch-gateway (see there for how the gateway starts).
QtObject {
    id: root

    property string hermesBin: "hermes"
    property string profile: ""
    property string cwd: ""

    readonly property bool running: active
    // Last stderr lines, newest last; the likely reason when the process dies.
    property var stderrTail: []

    // One frame printed by the gateway (without its line end).
    signal frame(string text)
    // The process ended; `code` is its exit code (-1 when it never started), or
    // the signal that killed it when `crashed`.
    signal closed(int code)

    property bool active: false
    property int exitCode: -1
    property bool crashed: false

    function start(): void {
        if (active || proc.running)
            return;
        stderrTail = [];
        exitCode = -1;
        crashed = false;
        active = true;
        proc.running = true;
    }

    // SIGTERM, which the gateway answers like end of input (it flushes its
    // sessions), and SIGKILL if it does not leave.
    function stop(): void {
        if (proc.running) {
            proc.running = false;
            killTimer.restart();
        } else if (active) {
            ended();
        }
    }

    function send(text: string): void {
        if (proc.running)
            proc.write(text + "\n");
    }

    function ended(): void {
        if (!active || proc.running)
            return;
        killTimer.stop();
        active = false;
        closed(exitCode);
    }

    function logStderr(line: string): void {
        const text = line.trim();
        if (text === "")
            return;
        console.log("hermes[" + profile + "] " + text);
        const tail = stderrTail.concat([text.length > 300 ? text.substring(0, 300) : text]);
        stderrTail = tail.length > 20 ? tail.slice(tail.length - 20) : tail;
    }

    property Process proc: Process {
        stdinEnabled: true
        command: ["bash", Quickshell.shellPath("hermes/launch-gateway"), root.hermesBin, root.profile]
        workingDirectory: root.cwd
        stdout: SplitParser {
            onRead: data => root.frame(data)
        }
        stderr: SplitParser {
            onRead: data => root.logStderr(data)
        }
        onExited: (code, status) => {
            root.exitCode = code;
            // QProcess::CrashExit: `code` is then the signal that ended it.
            root.crashed = status === 1;
            root.ended();
        }
        // Covers a spawn that failed, where `exited` may not fire; deferred so
        // that `exited`, when it does fire, reports the exit code first.
        onRunningChanged: {
            if (!running)
                Qt.callLater(root.ended);
        }
    }

    // A gateway that ignores SIGTERM.
    property Timer killTimer: Timer {
        interval: 5000
        onTriggered: {
            if (root.proc.running)
                root.proc.signal(9);
        }
    }

    Component.onDestruction: {
        killTimer.stop();
        proc.running = false;
    }
}
