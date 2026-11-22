pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs

// The night light: a blue-light filter by hyprsunset (Hyprland's own, through
// hyprland-ctm-control).
//
// How hyprsunset works (https://wiki.hypr.land/Hypr-Ecosystem/hyprsunset/):
// started with `--temperature <K>` it applies that colour temperature for as
// long as it runs, and the colours go back to normal when it exits. It also
// reads ~/.config/hypr/hyprsunset.conf (profiles by time of day) when there is
// one, and can be steered through `hyprctl hyprsunset`; this shell does neither:
// it starts hyprsunset itself with the temperature on the command line, stops it
// to turn the night light off, and restarts it to change the temperature. The
// process is a child of the shell, so it ends with the shell.
//
// Settings.nightLight is on/off, Settings.nightLightTemp the temperature in K.
// Nothing here changes them. A shell that starts with the night light on
// starts hyprsunset (reconcile() does it; call it once when the shell is up).
//
// hyprsunset is not part of this repo's package lists: when it is not installed
// `status` says which package is missing and nothing is started.
Singleton {
    id: root

    readonly property bool wanted: Settings.nightLight
    readonly property int kelvin: Settings.nightLightTemp

    // The command, as configured (Config.hyprsunsetBin).
    readonly property string bin: Config.hyprsunsetBin
    // The package that has it.
    readonly property string packageName: "hyprsunset"

    // What the last look for the command found: unknown | missing | foreign | ready.
    // foreign: installed, but a hyprsunset the shell did not start is running.
    property string probeResult: "unknown"

    // hyprsunset (started by the shell) is running.
    readonly property bool running: proc.running

    // The temperature it was started with.
    property int appliedKelvin: 0

    // Why it is not running although it should be, "" when there is nothing wrong.
    property string failure: ""

    // The night light can be turned on from here.
    readonly property bool usable: probeResult === "ready" || running

    readonly property string missingText: bin === packageName
        ? "hyprsunset is not installed. Install the package 'hyprsunset' (Arch: pacman -S hyprsunset; Nix: nixpkgs#hyprsunset)."
        : "'" + bin + "' was not found. Install the package 'hyprsunset' or point hyprsunsetBin in config.json at it."

    // One line for the settings: what the night light is doing, or what stops it.
    readonly property string status: {
        if (probeResult === "unknown")
            return "looking for " + bin + "...";
        if (probeResult === "missing")
            return missingText;
        if (failure !== "")
            return failure;
        if (probeResult === "foreign" && !running)
            return wanted ? "another hyprsunset (not started by the shell) is running; stop it, then switch this off and on again" : "ready, but another hyprsunset (not started by the shell) is running";
        if (!wanted)
            return "off";
        return running ? "on, " + appliedKelvin + " K" : "starting...";
    }

    // `status` is a complaint.
    readonly property bool problem: probeResult === "missing" || failure !== "" || (probeResult === "foreign" && !running && wanted)

    property bool stopping: false
    property bool again: false
    property var recent: []

    // Looks for the command again (it may have been installed since).
    function refresh(): void {
        if (!probe.running && !proc.running)
            probe.running = true;
    }

    // Makes the process match Settings: started when on, stopped when off, started
    // anew when the temperature moved.
    function reconcile(): void {
        if (!wanted) {
            again = false;
            failure = "";
            if (proc.running && !stopping) {
                stopping = true;
                proc.running = false;
            }
            return;
        }
        if (proc.running) {
            if (stopping || appliedKelvin !== kelvin) {
                again = true;
                if (!stopping) {
                    stopping = true;
                    proc.running = false;
                }
            }
            return;
        }
        if (!probe.running)
            probe.running = true;
    }

    function probed(text: string): void {
        const first = text.trim().split(/\s+/)[0];
        probeResult = first === "ready" || first === "foreign" ? first : "missing";
        if (wanted && probeResult === "ready" && !proc.running)
            launch();
    }

    function launch(): void {
        failure = "";
        recent = [];
        appliedKelvin = kelvin;
        proc.command = [bin, "--temperature", String(kelvin)];
        proc.running = true;
    }

    function remember(line: string): void {
        const text = line.trim();
        if (text === "")
            return;
        recent = recent.concat([text]).slice(-3);
    }

    function exited(code: int, status: int): void {
        const requested = stopping;
        stopping = false;
        if (again) {
            again = false;
            reconcile();
            return;
        }
        if (requested || !wanted)
            return;
        // QProcess::CrashExit (1): `code` is then the signal that ended it.
        failure = "hyprsunset stopped (" + (status === 1 ? "signal " + code : "exit code " + code) + ")"
            + (recent.length > 0 ? ": " + recent[recent.length - 1] : "")
            + "; switch the night light off and on to try again";
    }

    onWantedChanged: reconcile()

    // A stepper held down moves the temperature many times: restart once.
    onKelvinChanged: settle.restart()

    Timer {
        id: settle
        interval: 400
        onTriggered: root.reconcile()
    }

    // `bash -c` script: prints "missing", "foreign <path>" (the command exists
    // but a hyprsunset is already running) or "ready <path>".
    Process {
        id: probe

        command: ["bash", "-c", "path=$(command -v -- \"$1\") || { echo missing; exit 0; }; if pgrep -x -- \"$(basename -- \"$path\")\" >/dev/null 2>&1; then echo \"foreign $path\"; else echo \"ready $path\"; fi", "probe", root.bin]
        stdout: StdioCollector {
            onStreamFinished: root.probed(text)
        }
    }

    Process {
        id: proc

        stdout: SplitParser {
            onRead: line => root.remember(line)
        }
        stderr: SplitParser {
            onRead: line => root.remember(line)
        }
        onExited: (code, status) => root.exited(code, status)
    }

    Component.onCompleted: {
        reconcile();
        refresh();
    }

    Component.onDestruction: {
        if (proc.running)
            proc.running = false;
    }
}
