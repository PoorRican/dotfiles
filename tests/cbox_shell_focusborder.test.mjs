import { describe, expect, test } from "bun:test";

import * as F from "../configs/quickshell/cbox/windows/focusborder.mjs";

// The mockup's two-window layout on a 3440x1440 monitor: 28 px gaps, bar 44, windows from y = 72.
const monitor = { x: 0, y: 0, width: 3440, height: 1440, scale: 1 };
const left = { mapped: true, hidden: false, fullscreen: 0, at: [30, 74], size: [1674, 1336] };
const right = { mapped: true, hidden: false, fullscreen: 0, at: [1736, 74], size: [1674, 1336] };

describe("angle table", () => {
    test("is the one the rig measured: the stop-1 end at the corner", () => {
        expect(F.ANGLES).toEqual({ tl: 30, tr: 150, br: 210, bl: 330 });
    });
});

describe("nearestCorner", () => {
    test("a window left of the clock has its top-right corner nearest", () => {
        expect(F.nearestCorner(30, 74, 1674, 1336, 1720, 22)).toBe("tr");
    });
    test("a window right of the clock has its top-left corner nearest", () => {
        expect(F.nearestCorner(1736, 74, 1674, 1336, 1720, 22)).toBe("tl");
    });
    test("a tie goes to the first corner in the order tl, tr, br, bl", () => {
        expect(F.nearestCorner(28, 72, 3384, 1340, 1720, 22)).toBe("tl");
    });
    test("a window above the clock's height has its bottom corners nearest", () => {
        expect(F.nearestCorner(100, -900, 500, 400, 1720, 22)).toBe("br");
        expect(F.nearestCorner(2000, -900, 500, 400, 1720, 22)).toBe("bl");
    });
});

describe("chooseAngle", () => {
    test("left window 150, right window 30", () => {
        expect(F.chooseAngle(left, monitor, 22)).toBe(150);
        expect(F.chooseAngle(right, monitor, 22)).toBe(30);
    });
    test("the bottom-right window of the three-window layout is still 30", () => {
        const win = { ...right, at: [1736, 800], size: [1674, 610] };
        expect(F.chooseAngle(win, monitor, 22)).toBe(30);
    });
    test("a floating window is judged by its own geometry", () => {
        const win = { ...left, floating: true, at: [1500, 300], size: [400, 300] };
        expect(F.chooseAngle(win, monitor, 22)).toBe(150); // its left edge is 220 px left of the clock, its right edge 180 px right: top-right
        const near = { ...win, at: [1560, 300], size: [400, 300] }; // 160 left, 240 right: top-left
        expect(F.chooseAngle(near, monitor, 22)).toBe(30);
    });
    test("a monitor that is not at the origin, and a scaled one", () => {
        expect(F.chooseAngle({ ...left, at: [3470, 74] }, { ...monitor, x: 3440 }, 22)).toBe(150);
        // 2x scale: the layout is 1720 px wide, so the middle is at 860
        const scaled = { x: 0, y: 0, width: 3440, height: 2880, scale: 2 };
        expect(F.chooseAngle({ ...left, at: [10, 40], size: [800, 600] }, scaled, 22)).toBe(150);
        expect(F.chooseAngle({ ...left, at: [900, 40], size: [800, 600] }, scaled, 22)).toBe(30);
    });
    test("Quickshell's array-like geometry (not an Array) works too", () => {
        const win = { ...left, at: { 0: 30, 1: 74, length: 2 }, size: { 0: 1674, 1: 1336, length: 2 } };
        expect(F.chooseAngle(win, monitor, 22)).toBe(150);
        expect(F.chooseAngle({ ...left, at: { length: 0 } }, monitor, 22)).toBeNull();
        expect(F.chooseAngle({ ...left, at: ["a", "b"] }, monitor, 22)).toBeNull();
    });
    test("a fullscreen window has no border: nothing to turn", () => {
        expect(F.chooseAngle({ ...left, fullscreen: 2 }, monitor, 22)).toBeNull();
        expect(F.chooseAngle({ ...left, fullscreen: 3 }, monitor, 22)).toBeNull();
    });
    test("a maximized window keeps its border", () => {
        expect(F.chooseAngle({ ...left, fullscreen: 1, at: [28, 72], size: [3384, 1340] }, monitor, 22)).toBe(30);
    });
    test("windows that are not on the screen, and missing data", () => {
        expect(F.chooseAngle({ ...left, mapped: false }, monitor, 22)).toBeNull();
        expect(F.chooseAngle({ ...left, hidden: true }, monitor, 22)).toBeNull();
        expect(F.chooseAngle({}, monitor, 22)).toBeNull();
        expect(F.chooseAngle(null, monitor, 22)).toBeNull();
        expect(F.chooseAngle(left, null, 22)).toBeNull();
        expect(F.chooseAngle({ ...left, size: [0, 0] }, monitor, 22)).toBeNull();
        expect(F.chooseAngle(left, { x: 0, y: 0 }, 22)).toBeNull();
    });
});

describe("dispatchLua", () => {
    test("hex of a color", () => {
        expect(F.hex({ r: 1, g: 0.749, b: 0 })).toBe("ffbf00");
        expect(F.hex({ r: 0, g: 0, b: 0 })).toBe("000000");
    });
    test("sets the gradient and the inactive colour, for windows and groups", () => {
        const lua = F.dispatchLua(["ffbf00", "9d7122", "624e2a"], "3a3730", 150);
        expect(lua).toBe(
            '(function() hl.config({ general = { col = { active_border = { colors = { "rgba(ffbf00ff)", "rgba(9d7122ff)", "rgba(624e2aff)" }, angle = 150 }, inactive_border = "rgba(3a3730ff)" } }, '
            + 'group = { col = { border_active = { colors = { "rgba(ffbf00ff)", "rgba(9d7122ff)", "rgba(624e2aff)" }, angle = 150 } } } }) return hl.dsp.no_op() end)()');
    });
});
