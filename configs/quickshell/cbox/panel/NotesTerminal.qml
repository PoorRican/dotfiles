pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import QMLTermWidget 2.0
import qs

// The terminal of the notes tab: one QMLTermWidget (Arch package qmltermwidget)
// running `program filePath` in `workingDirectory`.
//
// This is the only file that imports QMLTermWidget. NotesTab loads it through a
// Loader, so a missing package disables the editor and nothing else.
//
// API used, from github.com/Swordfish90/qmltermwidget at ce8e09a (the commit
// the Arch package is built from):
//   QMLTermWidget      lib/TerminalDisplay.h   font, colorScheme, session,
//                      blinkingCursor, fullCursorHeight, copyClipboard(),
//                      pasteClipboard(); forceActiveFocus() is QQuickItem's
//   QMLTermSession     lib/ksession.h         initialWorkingDirectory,
//                      shellProgram, shellProgramArgs, startShellProgram(),
//                      getShellPID(), sendText(), signals started()/finished()
//   registration       src/qmltermwidget_plugin.cpp (import QMLTermWidget 2.0)
Item {
    id: root

    // Inputs; read once, when the process is started.
    property string program: "hx"
    property string workingDirectory: ""
    property string filePath: ""

    // true while the process runs.
    property bool running: false
    // true once it has ended, whatever the reason.
    property bool stopped: false

    // The process inherits Quickshell's environment, whose PATH may lack two
    // places the editor needs: Helix's `shell = ["hx-shell"]` and its `g x` run
    // hx-shell and obsidian-open-link from ~/.local/bin, and Helix itself may
    // come from home-manager.
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string searchPath: [
        home + "/.local/bin",
        home + "/.local/state/nix/profiles/home-manager/home-path/bin",
        Quickshell.env("PATH") || "/usr/local/bin:/usr/bin:/bin"
    ].join(":")

    function start(): void {
        stopped = false;
        session.shellProgram = "/usr/bin/env";
        session.shellProgramArgs = ["PATH=" + searchPath, program, filePath];
        session.startShellProgram();
        watchdog.restart();
    }

    function focusTerminal(): void {
        term.forceActiveFocus();
    }

    // Ask the running editor to open `path`: Esc to reach normal mode, then
    // `:open`. The previous buffer stays open (Helix auto-saves it). Returns
    // false when it cannot be done safely; the caller restarts the editor then.
    function openFile(path: string): bool {
        if (!running || /['`%\\\n\r]/.test(path))
            return false;
        // Esc and ':' in one write would read as Alt-':'.
        session.sendText("\x1b");
        openTimer.path = path;
        openTimer.restart();
        return true;
    }

    function markStopped(): void {
        if (stopped)
            return;
        running = false;
        stopped = true;
        watchdog.stop();
    }

    Timer {
        id: openTimer

        property string path: ""

        interval: 120
        onTriggered: session.sendText(":open '" + path + "'\r")
    }

    // `finished` is not emitted when the process is killed by a signal, and
    // `started` not when it cannot be spawned: look at the pid as well.
    Timer {
        id: watchdog

        interval: 1000
        repeat: true
        onTriggered: {
            if (session.getShellPID() > 0)
                root.running = true;
            else
                root.markStopped();
        }
    }

    Shortcut {
        sequence: "Ctrl+Shift+C"
        enabled: term.activeFocus
        onActivated: term.copyClipboard()
    }

    Shortcut {
        sequence: "Ctrl+Shift+V"
        enabled: term.activeFocus
        onActivated: term.pasteClipboard()
    }

    QMLTermWidget {
        id: term

        anchors.fill: parent
        anchors.margins: Theme.pad / 2

        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        // Only named schemes can be selected; this one is the closest dark one
        // to the shell palette. Helix paints its own colours on top of it.
        colorScheme: "DarkPastels"
        blinkingCursor: false
        fullCursorHeight: true

        session: QMLTermSession {
            id: session

            initialWorkingDirectory: root.workingDirectory
            onStarted: root.running = true
            onFinished: root.markStopped()
        }
    }

    Component.onCompleted: start()
}
