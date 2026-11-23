import { describe, expect, test } from "bun:test";

import * as Rules from "../configs/quickshell/cbox/bar/visibility.mjs";

// The shapes are what Hyprland 0.56 prints for `hyprctl monitors -j` and
// `hyprctl clients -j`, cut down to the fields the rules read.
const monitor = { id: 1, name: "DP-1", activeWorkspace: { id: 2, name: "2" }, specialWorkspace: { id: 0, name: "" } };

function client(extra) {
    return { mapped: true, hidden: false, monitor: 1, workspace: { id: 2, name: "2" }, fullscreen: 0, ...extra };
}

describe("visibleWorkspaces", () => {
    test("is the active workspace", () => {
        expect(Rules.visibleWorkspaces(monitor)).toEqual([2]);
    });

    test("adds the scratchpad that is up, and ignores one that is not", () => {
        const up = { ...monitor, specialWorkspace: { id: -98, name: "special:magic" } };
        expect(Rules.visibleWorkspaces(up)).toEqual([2, -98]);
        expect(Rules.visibleWorkspaces(monitor)).toEqual([2]);
    });

    test("is empty for no monitor", () => {
        expect(Rules.visibleWorkspaces(null)).toEqual([]);
        expect(Rules.visibleWorkspaces({})).toEqual([]);
    });
});

describe("fullscreenOnMonitor", () => {
    test("true for a fullscreen window on the visible workspace", () => {
        expect(Rules.fullscreenOnMonitor(monitor, [client({ fullscreen: 2 })])).toBe(true);
    });

    test("true for fullscreen plus maximized (mode 3)", () => {
        expect(Rules.fullscreenOnMonitor(monitor, [client({ fullscreen: 3 })])).toBe(true);
    });

    test("false for a maximized window: it keeps to the area the bar leaves", () => {
        expect(Rules.fullscreenOnMonitor(monitor, [client({ fullscreen: 1 })])).toBe(false);
    });

    test("false for ordinary windows", () => {
        expect(Rules.fullscreenOnMonitor(monitor, [client({}), client({})])).toBe(false);
    });

    test("false for a fullscreen window on another workspace or another monitor", () => {
        expect(Rules.fullscreenOnMonitor(monitor, [client({ fullscreen: 2, workspace: { id: 5, name: "5" } })])).toBe(false);
        expect(Rules.fullscreenOnMonitor(monitor, [client({ fullscreen: 2, monitor: 0 })])).toBe(false);
    });

    test("false for an unmapped or hidden fullscreen window", () => {
        expect(Rules.fullscreenOnMonitor(monitor, [client({ fullscreen: 2, mapped: false })])).toBe(false);
        expect(Rules.fullscreenOnMonitor(monitor, [client({ fullscreen: 2, hidden: true })])).toBe(false);
    });

    test("true for a fullscreen window on the scratchpad that is up", () => {
        const up = { ...monitor, specialWorkspace: { id: -98, name: "special:magic" } };
        expect(Rules.fullscreenOnMonitor(up, [client({ fullscreen: 2, workspace: { id: -98, name: "special:magic" } })])).toBe(true);
        expect(Rules.fullscreenOnMonitor(monitor, [client({ fullscreen: 2, workspace: { id: -98, name: "special:magic" } })])).toBe(false);
    });

    test("skips entries it cannot read, and answers false for no data", () => {
        expect(Rules.fullscreenOnMonitor(monitor, [null, undefined, "x", client({ fullscreen: 2 })])).toBe(true);
        expect(Rules.fullscreenOnMonitor(null, [client({ fullscreen: 2 })])).toBe(false);
        expect(Rules.fullscreenOnMonitor(monitor, null)).toBe(false);
        expect(Rules.fullscreenOnMonitor({ activeWorkspace: { id: 2 } }, [client({ fullscreen: 2 })])).toBe(false);
    });
});

describe("barState", () => {
    test("docked when wanted and nothing covers the screen, whatever the pointer does", () => {
        expect(Rules.barState(true, false, false)).toBe("docked");
        expect(Rules.barState(true, false, true)).toBe("docked");
    });

    test("not docked behind a fullscreen window: hidden until the pointer reveals it", () => {
        expect(Rules.barState(true, true, false)).toBe("hidden");
        expect(Rules.barState(true, true, true)).toBe("revealed");
    });

    test("not docked when the user hid it: the pointer reveals it the same way", () => {
        expect(Rules.barState(false, false, false)).toBe("hidden");
        expect(Rules.barState(false, false, true)).toBe("revealed");
        expect(Rules.barState(false, true, true)).toBe("revealed");
    });
});

describe("revealHeld", () => {
    test("held while the pointer is on the edge, the bar or a drop-down, or a drop-down is open", () => {
        expect(Rules.revealHeld(true, false, false, false)).toBe(true);
        expect(Rules.revealHeld(false, true, false, false)).toBe(true);
        expect(Rules.revealHeld(false, false, true, false)).toBe(true);
        expect(Rules.revealHeld(false, false, false, true)).toBe(true);
    });

    test("not held when none of them is", () => {
        expect(Rules.revealHeld(false, false, false, false)).toBe(false);
        expect(Rules.revealHeld(undefined, null, 0, "")).toBe(false);
    });
});
