pragma Singleton

import QtQuick
import Quickshell
import qs
import "wake.mjs" as W

// Keep awake, after Amphetamine: a session holds off the idle lock and the display
// going dark, for a chosen time or until it is ended. This is the session's state.
// wake/WakeHold.qml holds the idle inhibitor while `active` and answers IPC; the bar's
// pill (bar/items/WakeItem.qml) shows the session and its drop-down (WakePanel.qml)
// starts, extends and ends it.
//
// Times are wall-clock ms, so a session whose end passed while the machine slept ends
// on the next tick. A session lasts as long as the shell: the inhibitor belongs to the
// shell's surface, so restarting the shell ends it, as quitting Amphetamine does.
Singleton {
    id: root

    property bool active: false
    // When the session started and when it ends; `until` 0: it has no time limit.
    property real started: 0
    property real until: 0
    // The duration it was started with, in minutes (0: no limit); -1 once extended.
    property int preset: -1
    // The time the countdown is worked out from: ticks once a second while on.
    property real now: Date.now()

    readonly property bool timed: active && until > 0
    readonly property int secondsLeft: timed ? W.secondsLeft(until, now) : 0
    // "41:59", "" when there is no countdown.
    readonly property string left: timed ? W.countdown(secondsLeft) : ""
    // How much of the session is still to run, 1..0.
    readonly property real share: timed ? W.share(started, until, now) : 0
    // "18:42", "tomorrow 06:42".
    readonly property string endText: timed ? clockText(until) : ""
    readonly property string startText: active ? clockText(started) : ""

    function clockText(ms: real): string {
        const days = W.dayOffset(ms, now);
        const at = new Date(ms);
        const time = Qt.formatDateTime(at, "HH:mm");
        if (days === 0)
            return time;
        if (days === 1 || days === -1)
            return (days === 1 ? "tomorrow " : "yesterday ") + time;
        return Qt.formatDateTime(at, "ddd d MMM HH:mm");
    }

    // A session of `minutes` (0: no time limit; at most a day) from now, in place of
    // the one that runs. It becomes what a right click on the pill starts.
    function start(minutes: int): void {
        const length = Math.max(0, Math.min(W.MAX_MINUTES, minutes));
        const t = Date.now();
        now = t;
        started = t;
        until = W.endOf(t, length);
        preset = length;
        active = true;
        Settings.wakeMinutes = length;
        // The countdown ticks on whole seconds from the start.
        ticker.restart();
    }

    // The running session ends `minutes` later. Nothing for a session without an end.
    function extend(minutes: int): void {
        if (!timed)
            return;
        now = Date.now();
        until = W.extended(until, now, minutes);
        preset = -1;
    }

    function stop(): void {
        active = false;
        started = 0;
        until = 0;
        preset = -1;
    }

    // Ends the session that runs, or starts one of the last duration picked.
    function toggle(): void {
        if (active)
            stop();
        else
            start(Settings.wakeMinutes);
    }

    function tick(): void {
        now = Date.now();
        if (timed && W.secondsLeft(until, now) <= 0)
            stop();
    }

    Timer {
        id: ticker

        interval: 1000
        repeat: true
        running: root.active
        onTriggered: root.tick()
    }
}
