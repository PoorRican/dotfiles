// The two idle timers of configs/hypr/hypridle.conf, as far as the settings
// drop-down edits them: how they are found in the packaged config, what values
// are acceptable, and how an override copy is made from the packaged text.
//
// The override is the packaged config with the digits of two `timeout` values
// replaced and every other byte left alone: the `general` block, the inhibit
// setting, the lock command, the DPMS commands, comments, line ends. Which
// listener is which is read from its `on-timeout` command: the lock listener
// runs hyprlock (or asks logind to lock), the display-off listener drives DPMS.
// A config that does not have exactly one of each is refused instead of guessed.
//
// Nothing here suspends the machine: a listener whose commands mention suspend
// or hibernate is never edited, and the only values written are the lock and
// display-off timeouts, validated by `validate`.

export const MIN_LOCK_SECONDS = 60;
export const MAX_MINUTES = 24 * 60;

const LOCK_COMMAND = /hyprlock|lock-session/;
const DPMS_COMMAND = /dpms/;
const SLEEP_COMMAND = /suspend|hibernate|hybrid-sleep|sleep\.target/;

function minutesText(seconds) {
    return seconds % 60 === 0 ? String(seconds / 60) : (seconds / 60).toFixed(1);
}

// Lines with their terminators, so that joining them gives back the text.
function lines(text) {
    return text.match(/[^\n]*\n|[^\n]+$/g) ?? [];
}

function content(line) {
    return line.replace(/\r?\n$/, "");
}

function keyValue(line, key) {
    const m = content(line).replace(/#.*$/, "").match(/^\s*([A-Za-z0-9_.-]+)\s*=\s*(.*?)\s*$/);
    return m !== null && m[1] === key ? m[2] : null;
}

// Every listener block: { onTimeout, onResume, timeouts: [{ line, seconds }] }.
function listeners(all) {
    const found = [];
    let depth = 0;
    let current = null;
    for (let i = 0; i < all.length; ++i) {
        const code = content(all[i]).replace(/#.*$/, "").trim();
        if (depth === 0 && /^listener\s*\{$/.test(code)) {
            current = { onTimeout: "", onResume: "", timeouts: [], unreadable: [] };
            found.push(current);
            depth = 1;
            continue;
        }
        if (code.endsWith("{")) {
            ++depth;
            continue;
        }
        if (code === "}") {
            depth = Math.max(0, depth - 1);
            if (depth === 0)
                current = null;
            continue;
        }
        if (current === null || depth !== 1)
            continue;
        const onTimeout = keyValue(all[i], "on-timeout");
        const onResume = keyValue(all[i], "on-resume");
        if (onTimeout !== null)
            current.onTimeout = onTimeout;
        if (onResume !== null)
            current.onResume = onResume;
        if (keyValue(all[i], "timeout") !== null) {
            const m = content(all[i]).match(/^(\s*timeout\s*=\s*)(\d+)(\s*(?:#.*)?)$/);
            if (m === null)
                current.unreadable.push(i);
            else
                current.timeouts.push({ line: i, seconds: Number(m[2]) });
        }
    }
    return found;
}

// { ok, message, lock: { line, seconds }, display: { line, seconds } }: where the
// two timeouts are in `text`. `ok` is false, with the reason in `message`, when
// the config does not have exactly one lock listener and one display-off listener
// with a plain numeric `timeout`, or when one of them also suspends.
export function parse(text) {
    const refuse = message => ({ ok: false, message, lock: null, display: null });
    const all = lines(text);
    const blocks = listeners(all);
    const pick = (name, pattern) => {
        const matching = blocks.filter(b => pattern.test(b.onTimeout));
        if (matching.length !== 1)
            return { error: "expected one " + name + " listener, found " + matching.length };
        const block = matching[0];
        if (SLEEP_COMMAND.test(block.onTimeout + " " + block.onResume))
            return { error: "the " + name + " listener also suspends the machine" };
        if (block.unreadable.length > 0 || block.timeouts.length !== 1)
            return { error: "the " + name + " listener needs exactly one numeric timeout" };
        return { value: block.timeouts[0] };
    };
    const lock = pick("lock", LOCK_COMMAND);
    if (lock.error !== undefined)
        return refuse(lock.error);
    const display = pick("display-off", DPMS_COMMAND);
    if (display.error !== undefined)
        return refuse(display.error);
    if (lock.value.line === display.value.line)
        return refuse("the lock and display-off listeners are the same listener");
    return { ok: true, message: "", lock: lock.value, display: display.value };
}

// Whole minutes for a timeout in seconds (the settings show minutes).
export function minutesOf(seconds) {
    return Math.round(seconds / 60);
}

// The seconds to write for a value the user chose in minutes: a timeout that
// is not a whole number of minutes and was not touched keeps its seconds.
export function secondsFor(minutes, currentSeconds) {
    return minutesOf(currentSeconds) === minutes ? currentSeconds : minutes * 60;
}

// { ok, message }: are these (seconds) timeouts acceptable? Lock at least one
// minute, display off not earlier than the lock, both whole and at most a day.
export function validate(lockSeconds, displaySeconds) {
    const bad = message => ({ ok: false, message });
    if (!Number.isInteger(lockSeconds) || !Number.isInteger(displaySeconds))
        return bad("timeouts must be whole numbers of seconds");
    if (lockSeconds < MIN_LOCK_SECONDS)
        return bad("lock timeout must be at least 1 minute (got " + minutesText(lockSeconds) + ")");
    if (displaySeconds < lockSeconds)
        return bad("display-off must not be earlier than the lock (lock " + minutesText(lockSeconds)
            + " min, display off " + minutesText(displaySeconds) + " min)");
    if (displaySeconds > MAX_MINUTES * 60)
        return bad("display-off timeout must be at most " + MAX_MINUTES + " minutes");
    return { ok: true, message: "" };
}

// { ok, message, text }: `packaged` with the two timeout values replaced, and
// nothing else changed. Refuses invalid timeouts and a packaged config whose
// timers cannot be told apart (see `parse`).
export function override(packaged, lockSeconds, displaySeconds) {
    const check = validate(lockSeconds, displaySeconds);
    if (!check.ok)
        return { ok: false, message: check.message, text: "" };
    const where = parse(packaged);
    if (!where.ok)
        return { ok: false, message: "packaged hypridle.conf: " + where.message, text: "" };
    const all = lines(packaged);
    for (const [slot, seconds] of [[where.lock, lockSeconds], [where.display, displaySeconds]])
        all[slot.line] = all[slot.line].replace(/^(\s*timeout\s*=\s*)\d+/, (_, head) => head + seconds);
    return { ok: true, message: "", text: all.join("") };
}

// Is `text` what `override(packaged, ...)` makes of the packaged config, for
// some pair of timeouts? False when the packaged config has changed since the
// override was written (the override then holds the old lock command and
// friends until it is written again).
export function derivedFrom(text, packaged) {
    const mine = parse(text);
    if (!mine.ok)
        return false;
    const made = override(packaged, mine.lock.seconds, mine.display.seconds);
    return made.ok && made.text === text;
}
