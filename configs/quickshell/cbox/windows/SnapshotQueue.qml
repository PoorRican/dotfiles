pragma Singleton

import QtQuick
import Quickshell

// Hands out the right to capture a window, a few at a time.
//
// A capture asks the compositor for a copy of the window at its full size (3440
// by 1440 for a maximised window) and keeps a buffer that big until it is let
// go. Capturing every window of a busy overview at once would hold the whole
// set of those buffers and make the integrated GPU render them in one burst, so
// WindowSnapshot waits here for a slot, and gives the slot back as soon as it
// has shrunk its frame to a thumbnail, has given up on it, or has waited a while
// for a compositor that does not answer.
//
// Waiting snapshots are served lowest `rank` first.
Singleton {
    id: root

    // Captures in flight at once.
    property int limit: 3

    // Slots in use (for tests and status output).
    property int running: 0

    property var _waiting: []

    // Snapshots in line for a slot (for tests and status output).
    function waiting(): int {
        return _waiting.length;
    }

    // Asks for a slot. `snap.begin()` is called when there is one; the snapshot
    // must call release(snap) when it is done, however it ends.
    function request(snap: var): void {
        if (_waiting.indexOf(snap) >= 0 || snap.holdsSlot)
            return;
        _waiting.push(snap);
        _waiting.sort((a, b) => a.rank - b.rank);
        pump();
    }

    // Gives the slot back, or leaves the line if the snapshot never got one.
    function release(snap: var): void {
        const i = _waiting.indexOf(snap);
        if (i >= 0)
            _waiting.splice(i, 1);
        if (snap.holdsSlot) {
            snap.holdsSlot = false;
            running -= 1;
            pump();
        }
    }

    function pump(): void {
        while (running < limit && _waiting.length > 0) {
            const next = _waiting.shift();
            next.holdsSlot = true;
            running += 1;
            next.begin();
        }
    }
}
