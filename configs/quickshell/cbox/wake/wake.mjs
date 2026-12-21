// Keep-awake sessions (wake/Wake.qml): the durations offered, where a session ends,
// and how the time left is written.
//
// A session runs from `started` to `until`, both wall-clock ms since the epoch;
// `until` 0 means it has no end and runs until it is ended by hand. Durations are
// whole minutes, 0 standing for "no time limit".

// The durations the drop-down offers, in minutes, as Amphetamine's menu does:
// minutes, hours, and no limit last.
export const PRESETS = [15, 30, 60, 120, 240, 480, 720, 0];

// The longest session, from now: starting or extending never goes past it.
export const MAX_MINUTES = 24 * 60;

const MINUTE = 60000;

// The end of a session of `minutes` started at `now`; 0 when it has no limit.
export function endOf(now, minutes) {
    return minutes > 0 ? now + Math.min(minutes, MAX_MINUTES) * MINUTE : 0;
}

// `until` moved `minutes` later, and no further than MAX_MINUTES from `now`. A
// session without an end keeps none.
export function extended(until, now, minutes) {
    if (until === 0)
        return 0;
    return Math.min(Math.max(until, now) + minutes * MINUTE, now + MAX_MINUTES * MINUTE);
}

// Whole seconds left at `now`, rounded: the clock ticks once a second from the
// session's start and a timer may fire a little early or late, so rounding (not
// ceil or floor) gives every second exactly once.
export function secondsLeft(until, now) {
    return Math.max(0, Math.round((until - now) / 1000));
}

// The share of the session still to run, 1 at the start down to 0 at the end.
export function share(started, until, now) {
    if (until <= started)
        return 0;
    return Math.min(1, Math.max(0, (until - now) / (until - started)));
}

function pad2(n) {
    return String(n).padStart(2, "0");
}

// The countdown: "4:07" and "41:59" under an hour, "1:41:59" from an hour.
export function countdown(seconds) {
    const h = Math.floor(seconds / 3600);
    const m = Math.floor(seconds % 3600 / 60);
    const s = seconds % 60;
    return h > 0 ? h + ":" + pad2(m) + ":" + pad2(s) : m + ":" + pad2(s);
}

// A duration in words: "15 min", "1 h", "1 h 30", "no limit".
export function durationLabel(minutes) {
    if (minutes <= 0)
        return "no limit";
    if (minutes < 60)
        return minutes + " min";
    const m = minutes % 60;
    return Math.floor(minutes / 60) + " h" + (m > 0 ? " " + pad2(m) : "");
}

// Days from the local date of `now` to the local date of `at`: 0 today, 1
// tomorrow, -1 yesterday. Counted on calendar dates, so a 23 or 25 hour day
// (daylight saving) is still one day.
export function dayOffset(at, now) {
    const day = ms => {
        const d = new Date(ms);
        return Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()) / 86400000;
    };
    return day(at) - day(now);
}
