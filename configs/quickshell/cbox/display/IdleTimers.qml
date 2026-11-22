pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "hypridle.mjs" as Idle

// The lock and display-off timers, as the display settings edit them.
//
// Idle handling stays with hypridle (see configs/hypr/hypridle.conf and bin/hypr-idle).
// This singleton never talks to hypridle; it
//   1. reads the packaged config ($XDG_CONFIG_HOME/hypr/hypridle.conf, the file
//      Home Manager installs) and, when there is one, the override
//      ($XDG_STATE_HOME/cbox-shell/hypridle.conf, Settings.dir),
//   2. writes the override: the packaged text with only the two timeout values
//      changed (display/hypridle.mjs), and
//   3. restarts the user service `hypr-idle.service`, so that the new timers
//      are read.
// Only a bin/hypr-idle that prefers the override uses it; the one that is
// deployed decides (the settings say so). Nothing here suspends the machine and
// no suspend listener is ever written.
//
// Timers are edited in whole minutes: `lockEdit` and `displayEdit` hold the
// values on show, apply() validates and writes them.
Singleton {
    id: root

    // ---- files ---------------------------------------------------------------

    readonly property string configHome: (Quickshell.env("XDG_CONFIG_HOME") || "") !== "" ? Quickshell.env("XDG_CONFIG_HOME") : (Quickshell.env("HOME") || "") + "/.config"
    readonly property string packagedPath: configHome + "/hypr/hypridle.conf"
    readonly property string overridePath: Settings.dir + "/hypridle.conf"

    // Text of the two files; empty when missing or unreadable. Kept from the
    // FileViews' textChanged, which is what announces a load, a reload and the
    // text just handed to setText (the `loaded` signal is not reliable for these).
    property string packagedText: ""
    property string overrideText: ""

    FileView {
        id: packagedFile

        path: root.packagedPath
        printErrors: false
        onTextChanged: root.packagedText = text()
        onLoadFailed: root.packagedText = ""
    }

    FileView {
        id: overrideFile

        path: root.overridePath
        printErrors: false
        atomicWrites: true
        onTextChanged: root.overrideText = text()
        onLoadFailed: root.overrideText = ""
        onSaved: root.written()
        onSaveFailed: error => {
            // What is on disk is what counts.
            overrideFile.reload();
            root.fail("could not write " + root.overridePath + " (" + error + ")");
        }
    }

    // ---- what is in them -------------------------------------------------------

    // Idle.parse of each file, or null while it is empty or missing.
    readonly property var packagedTimers: packagedText !== "" ? Idle.parse(packagedText) : null
    readonly property var overrideTimers: overrideText !== "" ? Idle.parse(overrideText) : null

    // The packaged config is there and has the two timers.
    readonly property bool known: packagedTimers !== null && packagedTimers.ok

    // An override is in use (hypr-idle takes it when it is readable).
    readonly property bool overridden: overrideText !== ""

    // The override is there but is not a copy with two timers: hypridle would
    // run on whatever it holds, which may be nothing.
    readonly property bool overrideBroken: overridden && (overrideTimers === null || !overrideTimers.ok)

    // The override was made from a different packaged config than today's: its
    // lock command and the rest are out of date. Applying again refreshes it.
    readonly property bool stale: overridden && !overrideBroken && known && !Idle.derivedFrom(overrideText, packagedText)

    // The timers hypridle runs with when the deployed hypr-idle picks the
    // override, in seconds; 0 while unknown.
    readonly property int lockSeconds: overridden && !overrideBroken ? overrideTimers.lock.seconds : (known ? packagedTimers.lock.seconds : 0)
    readonly property int displaySeconds: overridden && !overrideBroken ? overrideTimers.display.seconds : (known ? packagedTimers.display.seconds : 0)
    readonly property int lockMinutes: Idle.minutesOf(lockSeconds)
    readonly property int displayMinutes: Idle.minutesOf(displaySeconds)
    readonly property int packagedLockMinutes: known ? Idle.minutesOf(packagedTimers.lock.seconds) : 0
    readonly property int packagedDisplayMinutes: known ? Idle.minutesOf(packagedTimers.display.seconds) : 0

    // ---- editing -----------------------------------------------------------------

    property int lockEdit: 10
    property int displayEdit: 15

    // Edits not yet applied are not overwritten by a reload.
    property bool touched: false

    readonly property int maxMinutes: Idle.MAX_MINUTES

    // The timers `lockEdit` and `displayEdit` stand for, in seconds: a timer
    // that is not a whole number of minutes and was not touched keeps its seconds.
    readonly property int lockWanted: Idle.secondsFor(lockEdit, lockSeconds)
    readonly property int displayWanted: Idle.secondsFor(displayEdit, displaySeconds)

    // { ok, message }: is what is on show acceptable?
    readonly property var verdict: Idle.validate(lockWanted, displayWanted)

    // Differs from what is in effect.
    readonly property bool dirty: known && (lockWanted !== lockSeconds || displayWanted !== displaySeconds)

    function setLock(minutes: int): void {
        lockEdit = minutes;
        touched = true;
        notice = "";
    }

    function setDisplay(minutes: int): void {
        displayEdit = minutes;
        touched = true;
        notice = "";
    }

    // The edits show what is in effect. Called after the bindings that follow
    // a file load have all settled (lockMinutes and displayMinutes change one
    // after the other).
    function showCurrent(): void {
        lockEdit = lockMinutes;
        displayEdit = displayMinutes;
        touched = false;
    }

    function syncEdits(): void {
        if (!touched && known)
            showCurrent();
    }

    onLockSecondsChanged: Qt.callLater(syncEdits)
    onDisplaySecondsChanged: Qt.callLater(syncEdits)

    // ---- actions ---------------------------------------------------------------------

    // The outcome of the last action, for the settings to show; `failed` says
    // whether it is an error.
    property string notice: ""
    property bool failed: false
    property bool busy: false

    // Looks at both files again and drops edits not applied: the edits show
    // what is in effect now, and what the new load finds if that differs.
    function reload(): void {
        packagedFile.reload();
        overrideFile.reload();
        if (known)
            showCurrent();
        touched = false;
        notice = "";
        failed = false;
    }

    function fail(text: string): void {
        busy = false;
        failed = true;
        notice = text;
        console.warn("cbox IdleTimers: " + text);
    }

    // Validates what is on show, writes the override and restarts hypr-idle.service.
    // Timers equal to the packaged ones remove the override instead, so that an
    // override only exists while it differs.
    function apply(): void {
        if (busy)
            return;
        failed = false;
        if (!known) {
            fail("the packaged config " + packagedPath + " is missing or has no lock and display-off timers");
            return;
        }
        if (!verdict.ok) {
            fail(verdict.message);
            return;
        }
        const made = Idle.override(packagedText, lockWanted, displayWanted);
        if (!made.ok) {
            fail(made.message);
            return;
        }
        busy = true;
        notice = "writing " + overridePath;
        if (made.text === packagedText) {
            if (overridden)
                removeOverride();
            else
                finish("the timers already are the packaged ones; nothing to write");
            return;
        }
        overrideFile.setText(made.text);
    }

    // Drops the override: the packaged timers apply again.
    function usePackaged(): void {
        if (busy)
            return;
        failed = false;
        if (!overridden) {
            notice = "no override; the packaged timers are in use";
            return;
        }
        busy = true;
        notice = "removing " + overridePath;
        removeOverride();
    }

    function removeOverride(): void {
        remove.running = true;
    }

    function finish(text: string): void {
        busy = false;
        notice = text;
    }

    // The override is on disk (its text is already in `overrideText`: setText
    // announces it at once).
    function written(): void {
        restartService("wrote " + overridePath);
    }

    function restartService(done: string): void {
        doneText = done;
        restart.running = true;
    }

    property string doneText: ""

    Process {
        id: remove

        command: ["rm", "-f", "--", root.overridePath]
        stderr: StdioCollector {
            id: removeErrors
        }
        onExited: (code, status) => {
            overrideFile.reload();
            if (code !== 0)
                root.fail("could not remove " + root.overridePath + ": " + removeErrors.text.trim());
            else
                root.restartService("removed " + root.overridePath);
        }
    }

    Process {
        id: restart

        command: ["systemctl", "--user", "restart", "hypr-idle.service"]
        stderr: StdioCollector {
            id: restartErrors
        }
        onExited: (code, status) => {
            if (code !== 0) {
                const why = restartErrors.text.trim();
                root.fail(root.doneText + ", but restarting hypr-idle.service failed (exit " + code + (why !== "" ? ": " + why : "") + ")");
                return;
            }
            root.touched = false;
            root.showCurrent();
            root.finish(root.doneText + "; hypr-idle.service restarted");
        }
    }
}
