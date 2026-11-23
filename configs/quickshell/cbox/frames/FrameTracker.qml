pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import qs.windows
import "frames.mjs" as Logic
import "../windows/util.js" as Util

// What the overlay knows about the windows: where each one is, as of the last reading, and which of them are still moving.
//
// Hyprland animates a window into its place for about a second (the live config's spring takes 0.9 s to settle within a pixel)
// and reports the FINAL geometry as soon as the layout has changed, not the frames in between. Whatever the overlay draws for a
// window therefore has to be hidden while the window moves and shown again, with a short fade, once it has stopped. What starts
// a window moving is seen in one of two ways, and only the first is prompt:
//   - an event (a window opens or closes, moves to another workspace, floats or unfloats, goes fullscreen, a scratchpad is
//     shown, the workspace changes...): every window is held when the event arrives, since which of them will move is only
//     known from the next reading; the windows that did not change are released by that reading, the others when their geometry
//     has been the same for `settle` ms. The event reaches the shell after the compositor has begun the animation, so a frame
//     or two of stale decoration is possible here too;
//   - no event at all: Hyprland sends none when a window is moved or resized with a bind or dragged with the pointer (it sends
//     activewindowv2 at the press and at the release and nothing in between; measured on the rig). Only the guard reading, every
//     `guardInterval` ms while there is something to show, compares the geometry with the last one; a change holds that window.
//     Until it does, the old decorations stay where the window was: on the rig that is up to about 0.1 s of stale accents,
//     plate and cut corners while the window already slides away. They are NOT hidden the moment the window starts to move.
//     A pointer drag that pauses for `settle` ms with the button held has its decorations back at the held place, and hides
//     again at the next reading after it moves on.
// A reading is one `refreshToplevels` and one `refreshMonitors` to Hyprland and a look at the answer: as soon as it has changed a
// window, else 70 ms later. The guard costs about 0.5 % of one core in the shell on the rig; nothing is drawn again unless a
// number in the answer is not the one before.
//
// `windows` and `monitors` are what the layout (frames.mjs layout()) is made from; `held` says which addresses are not to be
// drawn now.
Scope {
    id: root

    // The windows on the desktop, reduced to what frames.mjs needs, and the monitors.
    property var windows: []
    property var monitors: []

    // Addresses that are held: { address: true }.
    property var held: ({})

    // The window with focus, "" for none: what Hyprland's activewindowv2 events say (Quickshell's own idea of it starts empty and
    // is only filled by the first event, so a shell started on a desktop with a focused window would not know it), from the
    // focus history at the first reading.
    property string selected: ""
    property bool _focusKnown: false

    // Off: no layer is drawing anything, so nothing is read.
    property bool enabled: true

    // How long a window must have kept its geometry before its decoration comes back: the animation's length with some margin.
    property int settle: 750
    // How often the guard reads while nothing is moving, and how often while something is.
    property int guardInterval: 100
    property int burstInterval: 80

    Component.onCompleted: {
        if (enabled)
            read(0);
    }

    onEnabledChanged: {
        if (enabled) {
            read(0);
            return;
        }
        ask.stop();
        answer.stop();
        quick.stop();
        next.stop();
        titles.stop();
        windows = [];
        held = ({});
        _seen = ({});
        _until = ({});
        _provisional = ({});
        _signature = "";
        _started = false;
        _sawEvent = false;
    }

    // ---- events ---------------------------------------------------------------------------------

    // Events that can move any window. A reload resets what the compositor draws too.
    readonly property var moving: ({
        openwindow: true,
        closewindow: true,
        movewindowv2: true,
        changefloatingmode: true,
        fullscreen: true,
        workspacev2: true,
        activespecialv2: true,
        togglegroup: true,
        moveintogroup: true,
        moveoutofgroup: true,
        pin: true,
        moveworkspacev2: true,
        monitoraddedv2: true,
        monitorremoved: true,
        configreloaded: true
    })

    Connections {
        target: Hyprland

        enabled: root.enabled

        function onRawEvent(event): void {
            const name = event.name;
            if (root.moving[name] === true) {
                root._sawEvent = true;
                root.suspendAll();
                root.read(40);
            } else if (name === "activewindowv2") {
                root.selected = Util.canon(event.data);
                root._focusKnown = true;
                // The press of a drag sends this: look at the geometry at once, then keep looking while it changes.
                root.read(40);
            } else if (name === "windowtitlev2") {
                titles.restart();
            }
        }
    }

    // A title changed: the plate reads it again. No geometry is asked for.
    Timer {
        id: titles

        interval: 150
        onTriggered: root.apply(false)
    }

    // ---- state ----------------------------------------------------------------------------------

    // The last windows and monitors, as one string, to tell a reading that found something new from one that did not.
    property string _signature: ""
    property bool _started: false
    property bool _sawEvent: false
    // address -> the fingerprint of the window at the last reading, and until when (ms since the epoch) it is held.
    property var _seen: ({})
    property var _until: ({})
    // Held by an event until the first reading says whether the window changed.
    property var _provisional: ({})

    function suspendAll(): void {
        const prov = {};
        const held = {};
        for (const address in _seen) {
            prov[address] = true;
            held[address] = true;
        }
        _provisional = prov;
        setHeld(held);
    }

    function setHeld(map: var): void {
        // Only a change of the set is a change: bindings on `held` wake when the object is replaced.
        const a = Object.keys(map).sort().join();
        const b = Object.keys(held).sort().join();
        if (a !== b)
            held = map;
    }

    // ---- readings -------------------------------------------------------------------------------

    property bool _asked: false

    // Ask Hyprland for the windows and monitors after `delay` ms, and apply the answer 70 ms later.
    function read(delay: int): void {
        _asked = true;
        ask.interval = Math.max(1, delay);
        ask.restart();
    }

    Timer {
        id: ask

        onTriggered: {
            Hyprland.refreshToplevels();
            Hyprland.refreshMonitors();
            answer.restart();
        }
    }

    // The answer: as soon as Hyprland's reply has changed a window (Quickshell sets lastIpcObject only when it differs), or after
    // 70 ms when it changed none of them.
    Timer {
        id: answer

        interval: 70
        onTriggered: root.answered()
    }

    function answered(): void {
        answer.stop();
        quick.stop();
        root.apply(true);
        root._asked = false;
    }

    Instantiator {
        model: Hyprland.toplevels

        delegate: Connections {
            required property var modelData

            target: modelData

            function onLastIpcObjectChanged(): void {
                if (root._asked)
                    quick.restart();
            }
        }
    }

    Timer {
        id: quick

        interval: 8
        onTriggered: root.answered()
    }

    // The next reading (apply() sets how soon).
    Timer {
        id: next

        onTriggered: root.read(1)
    }

    function plain(w: var): var {
        const ipc = w.ipc;
        return {
            address: w.address,
            appId: w.appId,
            title: w.title,
            at: [ipc.at[0], ipc.at[1]],
            size: [ipc.size[0], ipc.size[1]],
            floating: w.floating,
            pinned: ipc.pinned === true,
            special: w.special,
            fullscreen: typeof ipc.fullscreen === "number" ? ipc.fullscreen : 0,
            grouped: ipc.grouped !== undefined && ipc.grouped !== null ? ipc.grouped.length : 0,
            focusHistory: w.focusHistory,
            workspaceId: w.wsId,
            workspaceName: w.wsName,
            monitor: typeof ipc.monitor === "number" ? ipc.monitor : -1,
            mapped: w.mapped
        };
    }

    function monitorsNow(): var {
        const out = [];
        const list = Hyprland.monitors.values;
        for (let i = 0; i < list.length; ++i) {
            const m = list[i];
            const j = m.lastIpcObject ? m.lastIpcObject : ({});
            const scale = m.scale > 0 ? m.scale : 1;
            const reserved = j.reserved !== undefined && j.reserved !== null && j.reserved.length >= 4 ? [j.reserved[0], j.reserved[1], j.reserved[2], j.reserved[3]] : [0, 0, 0, 0];
            out.push({
                id: m.id,
                name: m.name,
                x: m.x,
                y: m.y,
                width: m.width / scale,
                height: m.height / scale,
                reserved,
                // The answer of the last reading, which is what the windows' own geometry comes from.
                workspace: j.activeWorkspace && typeof j.activeWorkspace.id === "number" ? j.activeWorkspace.id
                    : (m.activeWorkspace !== null && m.activeWorkspace !== undefined ? m.activeWorkspace.id : -1),
                special: j.specialWorkspace && j.specialWorkspace.name ? j.specialWorkspace.name : ""
            });
        }
        return out;
    }

    // Takes the windows as they are now, decides which are held, and sets what the layers draw from. `geometry` is false when only a
    // title changed (no new answer from Hyprland, nothing to compare).
    function apply(geometry: bool): void {
        const now = Date.now();
        const list = Windows.windows;
        const snapshot = [];
        for (let i = 0; i < list.length; ++i) {
            const w = list[i];
            if (w.hasGeometry)
                snapshot.push(plain(w));
        }

        if (geometry && !_focusKnown) {
            for (const w of snapshot) {
                if (w.focusHistory === 0 && !w.special) {
                    selected = w.address;
                    break;
                }
            }
        }

        // The first reading that finds windows, after the shell started (or the overlay was switched on) and before any event, is a
        // desktop at rest: nothing is held.
        const first = geometry && !_started && !_sawEvent;
        if (geometry && snapshot.length > 0)
            _started = true;

        const seen = {};
        const until = {};
        const prov = {};
        const held = {};
        let moving = false;
        for (const w of snapshot) {
            const a = w.address;
            const fingerprint = Logic.fingerprint(w);
            let hold = _until[a] !== undefined ? _until[a] : 0;
            let provisional = _provisional[a] === true;
            if (geometry) {
                if (_seen[a] !== fingerprint) {
                    // New, or moved, or moved between workspaces: held until it has stood still for `settle`.
                    hold = first ? 0 : now + settle;
                    provisional = false;
                } else if (provisional) {
                    // The event did not touch this window.
                    provisional = false;
                }
            }
            seen[a] = geometry ? fingerprint : (_seen[a] !== undefined ? _seen[a] : fingerprint);
            until[a] = hold;
            if (provisional)
                prov[a] = true;
            if (provisional || now < hold) {
                held[a] = true;
                moving = true;
            }
        }
        _seen = seen;
        _until = until;
        _provisional = prov;
        // A new object only when a number in it differs: everything downstream is bound to these.
        const now_ = monitorsNow();
        const signature = JSON.stringify(snapshot) + JSON.stringify(now_);
        if (signature !== _signature) {
            _signature = signature;
            windows = snapshot;
            monitors = now_;
        }
        setHeld(held);

        // The next look, unless a title-only pass ended here (the reading that is under way carries on): soon while something moves,
        // every guardInterval while there are windows, and once a second on an empty desktop (the first reading of a starting shell
        // may come before Hyprland has said what windows there are; any later window opens with an event).
        if (!geometry || !enabled)
            return;
        next.interval = snapshot.length === 0 ? 1000 : (moving ? burstInterval : guardInterval);
        next.restart();
    }
}
