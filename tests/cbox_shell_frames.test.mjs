import { describe, expect, test } from "bun:test";

import * as F from "../configs/quickshell/cbox/frames/frames.mjs";

const gold = ["ffbf00", "9d7122", "624e2a"].map(s => ({ r: parseInt(s.slice(0, 2), 16) / 255, g: parseInt(s.slice(2, 4), 16) / 255, b: parseInt(s.slice(4, 6), 16) / 255 }));

function area(poly) {
    let a = 0;
    for (let i = 0; i < poly.length; ++i) {
        const p = poly[i];
        const q = poly[(i + 1) % poly.length];
        a += p[0] * q[1] - q[0] * p[1];
    }
    return Math.abs(a / 2);
}

// The mockup's two-window layout on the 3440 x 1440 monitor: 28 px gaps, the bar's 44 px reserved, border 2 px.
const monitor = { id: 0, x: 0, y: 0, width: 3440, height: 1440, reserved: [0, 44, 0, 0], workspace: 1, special: "" };
const crown = { outerHalf: 230, depth: 16 };

function win(address, at, size, extra) {
    return Object.assign({
        address, appId: "kitty", title: "", at, size, floating: false, pinned: false, special: false, fullscreen: 0, grouped: 0,
        focusHistory: 5, workspaceId: 1, workspaceName: "1", monitor: 0, mapped: true
    }, extra || {});
}

const left = win("a", [30, 74], [1674, 1336], { appId: "com.mitchellh.ghostty", title: "hx collector.rs", focusHistory: 0 });
const right = win("b", [1736, 74], [1674, 1336], { focusHistory: 1 });

function context(extra) {
    return Object.assign({ selected: "a", clockY: 22, crown, accents: true, plates: true, cuts: true, wallpaper: true }, extra || {});
}

const measure = text => 9 * text.length;

describe("the gradient field", () => {
    const cases = { 30: [0, 0], 150: [1, 0], 210: [1, 1], 330: [0, 1] };
    for (const [angle, [nx, ny]] of Object.entries(cases)) {
        test(`${angle} degrees puts stop 1 at the corner (${nx}, ${ny}) and the last stop at the opposite one`, () => {
            const axis = F.fieldAxis(Number(angle));
            expect(F.fieldProgress(axis, 1000, 600, nx * 1000, ny * 600)).toBeCloseTo(0, 2);
            expect(F.fieldProgress(axis, 1000, 600, (1 - nx) * 1000, (1 - ny) * 600)).toBeCloseTo(1, 2);
            expect(F.fieldProgress(axis, 1000, 600, (1 - nx) * 1000, ny * 600)).toBeCloseTo(0.5, 1);
        });
    }

    test("is normalised to the window, so a wide window has the same corners as a narrow one", () => {
        const axis = F.fieldAxis(30);
        expect(F.fieldProgress(axis, 3000, 300, 3000, 0)).toBeCloseTo(F.fieldProgress(axis, 300, 3000, 300, 0), 6);
    });

    test("colours: the stops at 0, 1/2 and 1, and something between them in OkLab", () => {
        const at = p => F.fieldColor(gold, p);
        expect(at(0).r).toBeCloseTo(gold[0].r, 3);
        expect(at(0.5).g).toBeCloseTo(gold[1].g, 3);
        expect(at(1).b).toBeCloseTo(gold[2].b, 3);
        const mid = at(0.25);
        expect(mid.r).toBeLessThan(gold[0].r);
        expect(mid.r).toBeGreaterThan(gold[1].r);
    });

    test("OkLab survives a round trip", () => {
        const c = { r: 0.2, g: 0.6, b: 0.9 };
        const back = F.fromOklab(F.toOklab(c));
        expect(back.r).toBeCloseTo(c.r, 4);
        expect(back.g).toBeCloseTo(c.g, 4);
        expect(back.b).toBeCloseTo(c.b, 4);
    });

    test("fieldGradient: two colours along the field's own direction over a rect", () => {
        const axis = F.fieldAxis(30);
        const g = F.fieldGradient(axis, 1000, 600, { x0: 100, y0: 50, x1: 200, y1: 80 }, gold, [100, 50]);
        // The lowest field value is at the top-left of the rect for 30 degrees.
        expect(g.x1).toBeCloseTo(0, 6);
        expect(g.y1).toBeCloseTo(0, 6);
        expect(g.x2).toBeGreaterThan(0);
        expect(g.y2).toBeGreaterThan(0);
        const start = F.fieldColor(gold, F.fieldProgress(axis, 1000, 600, 100, 50));
        expect(g.c0.r).toBeCloseTo(start.r, 6);
    });
});

describe("thicken", () => {
    test("a straight line becomes a rectangle of its width", () => {
        const poly = F.thicken([[0, 10.5], [20, 10.5]], 1);
        expect(area(poly)).toBeCloseTo(20, 6);
    });
    test("a right angle is mitred: no notch at the outer corner", () => {
        const poly = F.thicken([[0, 5.5], [20, 5.5], [20, 30]], 1);
        expect(poly.some(p => Math.abs(p[0] - 20.5) < 1e-9 && Math.abs(p[1] - 5) < 1e-9)).toBe(true);
        expect(area(poly)).toBeCloseTo(20 + 24.5 - 0.0, 0);
    });
});

describe("corner shapes", () => {
    const cut = F.cornerShapes(16);
    const square = F.cornerShapes(0);

    test("the wedge is the triangle of the cut plus the reach under the line", () => {
        expect(cut.wedge[0]).toEqual([0, 0]);
        expect(cut.wedge[1][0]).toBeCloseTo(16 + Math.SQRT2, 6);
        expect(cut.wedge[2][1]).toBeCloseTo(16 + Math.SQRT2, 6);
    });

    test("the frame line runs along the cut and 8 px past it on both legs, 2 px wide", () => {
        const xs = cut.line.map(p => p[0]);
        const ys = cut.line.map(p => p[1]);
        expect(Math.max(...xs)).toBe(24);
        expect(Math.max(...ys)).toBe(24);
        // 2 px legs of 8 px each plus the diagonal band: 2 * 16 + the band's area.
        expect(area(cut.line)).toBeGreaterThan(2 * 8 * 2);
        expect(cut.line.some(p => p[0] === 2 && p[1] === 24)).toBe(true);
    });

    test("a square corner has no wedge and no cut line", () => {
        expect(square.wedge).toBeNull();
        expect(square.line).toBeNull();
    });

    test("the accent's straight runs sit on pixel rows and columns (half-pixel centres, 1 px wide)", () => {
        for (const s of [cut, square]) {
            const line = s.accentLine;
            for (let i = 0; i < line.length - 1; ++i) {
                const [x0, y0] = line[i];
                const [x1, y1] = line[i + 1];
                if (x0 === x1)
                    expect(x0 % 1).toBeCloseTo(0.5, 9);
                if (y0 === y1)
                    expect(y0 % 1).toBeCloseTo(0.5, 9);
            }
        }
    });

    test("the accent runs 64 px along each leg and steps out 3.5 px to the frame line", () => {
        const line = square.accentLine;
        // [jog end, leg end, corner, leg end, jog end]
        expect(line[0][0]).toBeCloseTo(2, 9);
        expect(line[1][0]).toBeCloseTo(5.5, 9);
        expect(line[1][1] - line[2][1]).toBeCloseTo(64, 0);
        expect(line[3][0] - line[2][0]).toBeCloseTo(64, 0);
        expect(line[4][1]).toBeCloseTo(2, 9);
    });

    test("the cut accent keeps 5.5 px from the cut edge along the diagonal", () => {
        const [, , ta, tb] = cut.accentLine;
        // The diagonal through ta and tb: x + y = 16 + 5.5 * sqrt(2); its distance from x + y = 16 is 5.5.
        expect((ta[0] + ta[1] - 16) / Math.SQRT2).toBeCloseTo(5.5, 6);
        expect((tb[0] + tb[1] - 16) / Math.SQRT2).toBeCloseTo(5.5, 6);
    });

    test("mirroring moves a corner to the others and keeps its area", () => {
        const a = area(cut.accent);
        for (const which of ["tl", "tr", "br", "bl"])
            expect(area(F.mirror(cut.accent, which, 100, 80))).toBeCloseTo(a, 6);
        expect(F.mirror([[10, 10]], "tr", 100, 80)).toEqual([[90, 10]]);
        expect(F.mirror([[10, 10]], "br", 100, 80)).toEqual([[90, 70]]);
        expect(F.mirror([[10, 10]], "bl", 100, 80)).toEqual([[10, 70]]);
        expect(F.cornerOrigin("br", 1000, 600, 80)).toEqual([920, 520]);
    });
});

describe("plate text", () => {
    const text = title => F.plateText("com.mitchellh.ghostty", title);

    test("an editor's command line names the file", () => {
        expect(text("hx collector.rs")).toBe("collector.rs");
        expect(text("nvim -u NONE src/main.rs")).toBe("main.rs");
        expect(text("sudo vim /etc/fstab")).toBe("fstab");
        expect(text("hx")).toBe("hx");
        expect(text("hx -c config.toml")).toBe("config.toml");
    });

    test("an editor's own title names the file", () => {
        expect(text("collector.rs + (~/src) - NVIM")).toBe("collector.rs");
        expect(text("main.rs (~/src/app) - VIM")).toBe("main.rs");
    });

    test("another command is named without its arguments", () => {
        expect(text("journalctl -fu collector")).toBe("journalctl");
        expect(text("sudo journalctl -fu x")).toBe("journalctl");
        expect(text("git log --oneline")).toBe("git");
        expect(text("sh")).toBe("sh");
    });

    test("a directory is its last component", () => {
        expect(text("~/dotfiles")).toBe("dotfiles");
        expect(text("/home/swe/dotfiles/")).toBe("dotfiles");
        expect(text("swe@cbox: ~/kairos-infra")).toBe("kairos-infra");
        expect(text("~")).toBe("~");
        expect(text("swe@cbox:~")).toBe("~");
    });

    test("free text stays, without the glyphs in front of it", () => {
        expect(text("Claude Code")).toBe("Claude Code");
        expect(text("\u2733 Claude Code")).toBe("Claude Code");
        expect(text("\u280b building the thing")).toBe("building the thing");
    });

    test("an empty or ghost title falls back to the terminal's name", () => {
        expect(text("")).toBe("ghostty");
        expect(text("\ud83d\udc7b")).toBe("ghostty");
    });

    test("a very long title is cut at 64 characters (the plate elides by width on top)", () => {
        const long = text("A very long title for a terminal window that will not fit on any plate however wide it grows");
        expect(long.length).toBe(64);
        expect(long.endsWith("\u2026")).toBe(true);
        expect(text("a-very-long-title-for-a-plate.rs").length).toBeLessThan(64);
    });

    test("only Ghostty is a terminal", () => {
        expect(F.isTerminal("com.mitchellh.ghostty")).toBe(true);
        expect(F.isTerminal("Com.Mitchellh.Ghostty")).toBe(true);
        expect(F.isTerminal("kitty")).toBe(false);
        expect(F.isTerminal("")).toBe(false);
        expect(F.isTerminal(undefined)).toBe(false);
    });
});

describe("plate texts", () => {
    test("one text per terminal window that has one, without repeats", () => {
        const a = win("a", [0, 0], [500, 500], { appId: "com.mitchellh.ghostty", title: "hx a.rs" });
        const b = win("b", [0, 0], [500, 500], { appId: "com.mitchellh.ghostty", title: "hx a.rs" });
        const c = win("c", [0, 0], [500, 500], { appId: "com.mitchellh.ghostty", title: "journalctl -fu x" });
        const d = win("d", [0, 0], [500, 500], { appId: "kitty", title: "not a terminal here" });
        expect(F.plateTexts([a, b, c, d])).toEqual(["a.rs", "journalctl"]);
        expect(F.plateTexts([])).toEqual([]);
    });
});

describe("frame box and fingerprint", () => {
    test("the frame box is the window grown by the border, relative to the monitor", () => {
        const box = F.frameBox(win("x", [30, 74], [1674, 1336]), { x: 0, y: 0 });
        expect(box).toEqual({ x: 28, y: 72, w: 1678, h: 1340 });
        expect(F.frameBox(win("x", [3470, 74], [100, 100]), { x: 3440, y: 0 })).toEqual({ x: 28, y: 72, w: 104, h: 104 });
    });

    test("the fingerprint changes with geometry, workspace and floating, not with the title or focus", () => {
        const a = win("x", [30, 74], [1674, 1336]);
        const print = F.fingerprint(a);
        expect(F.fingerprint(win("x", [30, 74], [1674, 1336], { title: "other", focusHistory: 0 }))).toBe(print);
        expect(F.fingerprint(win("x", [31, 74], [1674, 1336]))).not.toBe(print);
        expect(F.fingerprint(win("x", [30, 74], [1600, 1336]))).not.toBe(print);
        expect(F.fingerprint(win("x", [30, 74], [1674, 1336], { workspaceId: 2 }))).not.toBe(print);
        expect(F.fingerprint(win("x", [30, 74], [1674, 1336], { floating: true }))).not.toBe(print);
        expect(F.fingerprint(win("x", [30, 74], [1674, 1336], { fullscreen: 2 }))).not.toBe(print);
    });
});

describe("stacking and what is on show", () => {
    test("floating windows are above tiled ones, the most recently focused topmost", () => {
        const tiled = F.stacking(win("t", [0, 0], [1, 1]));
        const float0 = F.stacking(win("f", [0, 0], [1, 1], { floating: true, focusHistory: 0 }));
        const float3 = F.stacking(win("f", [0, 0], [1, 1], { floating: true, focusHistory: 3 }));
        expect(float0).toBeGreaterThan(float3);
        expect(float3).toBeGreaterThan(tiled);
        expect(F.stacking(win("p", [0, 0], [1, 1], { floating: true, pinned: true, focusHistory: 9 }))).toBeGreaterThan(float0);
        expect(F.stacking(win("s", [0, 0], [1, 1], { special: true }))).toBeGreaterThan(float0);
        expect(F.stacking(win("m", [0, 0], [1, 1], { fullscreen: 1 }))).toBeGreaterThan(F.stacking(win("s", [0, 0], [1, 1], { special: true })));
    });

    test("a window is on show on its monitor's workspace, or on the scratchpad shown there", () => {
        expect(F.onShow(left, monitor)).toBe(true);
        expect(F.onShow(win("x", [0, 0], [500, 500], { workspaceId: 2, workspaceName: "2" }), monitor)).toBe(false);
        expect(F.onShow(win("x", [0, 0], [500, 500], { monitor: 1 }), monitor)).toBe(false);
        const scratch = win("x", [0, 0], [500, 500], { special: true, workspaceId: -98, workspaceName: "special:magic" });
        expect(F.onShow(scratch, monitor)).toBe(false);
        expect(F.onShow(scratch, Object.assign({}, monitor, { special: "special:magic" }))).toBe(true);
        expect(F.onShow(win("x", [0, 0], [500, 500], { mapped: false }), monitor)).toBe(false);
    });
});

describe("layout", () => {
    test("two tiled windows: both cut, all corners drawn, accents and angle on the selected one", () => {
        const entries = F.layout([left, right], monitor, context(), measure);
        expect(entries.length).toBe(2);
        const a = entries.find(e => e.address === "a");
        const b = entries.find(e => e.address === "b");
        expect(a.cut).toBe(16);
        expect(b.cut).toBe(16);
        expect(a.accents).toBe(true);
        expect(b.accents).toBe(false);
        expect(a.selected).toBe(true);
        expect(Object.values(a.corners).every(Boolean)).toBe(true);
        // The left window is left of the clock: its top-right corner is the nearest, and stop 1 goes there (150 degrees).
        expect(a.angle).toBe(150);
        expect(b.angle).toBe(30);
        expect(a.box).toEqual({ x: 28, y: 72, w: 1678, h: 1340 });
    });

    test("the switches turn each decoration off", () => {
        const none = F.layout([left, right], monitor, context({ accents: false, plates: false, cuts: false }), measure);
        expect(none.every(e => e.cut === 0 && !e.accents && e.plate === null)).toBe(true);
        const noWall = F.layout([left, right], monitor, context({ wallpaper: false }), measure);
        expect(noWall.every(e => e.cut === 0)).toBe(true);
    });

    test("a terminal has a plate, other windows have none", () => {
        const entries = F.layout([left, right], monitor, context(), measure);
        const a = entries.find(e => e.address === "a");
        expect(a.plate.text).toBe("collector.rs");
        expect(a.plate.show).toBe(true);
        expect(a.plate.x).toBe(112);
        expect(a.plate.y).toBe(-9);
        expect(a.plate.w).toBe(214);
        expect(entries.find(e => e.address === "b").plate).toBeNull();
    });

    test("the plate grows with a long title up to a limit, and a window too narrow for it has none", () => {
        const long = win("t", [30, 74], [1674, 1336], { appId: "com.mitchellh.ghostty", title: "a-very-long-file-name-for-a-plate.rs" });
        const entries = F.layout([long], monitor, context(), measure);
        expect(entries[0].plate.w).toBe(340);
        const narrow = win("t", [30, 74], [400, 600], { appId: "com.mitchellh.ghostty", title: "x" });
        expect(F.layout([narrow], monitor, context(), measure)[0].plate).toBeNull();
    });

    test("a window of another workspace gets nothing: no plate on a hidden terminal", () => {
        const hidden = win("h", [30, 74], [1674, 1336], { appId: "com.mitchellh.ghostty", title: "x", workspaceId: 2, workspaceName: "2" });
        expect(F.layout([hidden], monitor, context(), measure)).toEqual([]);
    });

    test("a fullscreen window on the monitor: nothing at all", () => {
        const full = win("f", [0, 0], [3440, 1440], { fullscreen: 2 });
        expect(F.layout([left, right, full], monitor, context(), measure)).toEqual([]);
    });

    test("a floating window over a tiled one: its corners stay square, the plate under it goes, the corner under it is not drawn", () => {
        const term = win("t", [30, 74], [1674, 1336], { appId: "com.mitchellh.ghostty", title: "hx a.rs" });
        // Covers the plate (112..326 x 63..93 of the terminal's box, i.e. x 140..354) and the top-left corner.
        const over = win("o", [100, 60], [800, 500], { floating: true, focusHistory: 0 });
        const entries = F.layout([term, over], monitor, context({ selected: "o" }), measure);
        const t = entries.find(e => e.address === "t");
        const o = entries.find(e => e.address === "o");
        expect(o.cut).toBe(0);
        expect(o.accents).toBe(true);
        expect(t.plate.show).toBe(false);
        expect(t.corners.tl).toBe(false);
        expect(t.corners.tr).toBe(true);
        // Bottom to top.
        expect(entries.map(e => e.address)).toEqual(["t", "o"]);
    });

    test("a floating window over empty desktop is cut and draws all corners", () => {
        const lonely = win("o", [800, 300], [800, 500], { floating: true, focusHistory: 0 });
        const entries = F.layout([lonely], monitor, context({ selected: "o" }), measure);
        expect(entries[0].cut).toBe(16);
    });

    test("a corner under the bar or the crown is never cut", () => {
        const high = win("o", [800, 30], [800, 500], { floating: true });
        expect(F.layout([high], monitor, context(), measure)[0].cut).toBe(0);
        const crownDrop = win("c", [1500, 52], [400, 500], { floating: true });
        expect(F.layout([crownDrop], monitor, context(), measure)[0].cut).toBe(0);
        // Without the bar reserved (hidden) there is nothing to be under.
        const bare = Object.assign({}, monitor, { reserved: [0, 0, 0, 0] });
        expect(F.layout([high], bare, context(), measure)[0].cut).toBe(16);
    });

    test("a plate under the bar's strip is not drawn", () => {
        const term = win("t", [30, 50], [1674, 800], { appId: "com.mitchellh.ghostty", title: "x", floating: true });
        expect(F.layout([term], monitor, context(), measure)[0].plate.show).toBe(false);
    });

    test("a scratchpad shown over the desktop dims it: no cuts then", () => {
        const scratch = win("s", [800, 300], [800, 500], { special: true, workspaceId: -98, workspaceName: "special:magic", floating: true });
        const shown = Object.assign({}, monitor, { special: "special:magic" });
        const entries = F.layout([left, scratch], shown, context(), measure);
        expect(entries.length).toBe(2);
        expect(entries.every(e => e.cut === 0)).toBe(true);
        // The scratchpad is above the desktop.
        expect(entries[1].address).toBe("s");
    });

    test("grouped windows and windows too small are left alone", () => {
        const grouped = win("g", [30, 74], [1674, 1336], { grouped: 2, appId: "com.mitchellh.ghostty", title: "x" });
        const entry = F.layout([grouped], monitor, context(), measure)[0];
        expect(entry.cut).toBe(0);
        expect(entry.plate).toBeNull();
        expect(F.layout([win("tiny", [0, 0], [1, 1], { floating: true })], monitor, context(), measure)).toEqual([]);
    });

    test("a maximized window hides what is under it and keeps square corners", () => {
        const max = win("m", [30, 74], [3380, 1336], { fullscreen: 1 });
        const entries = F.layout([left, max], monitor, context({ selected: "m" }), measure);
        expect(entries.find(e => e.address === "m").cut).toBe(0);
        // The windows beneath are covered at their corners.
        expect(entries.find(e => e.address === "a").corners.tl).toBe(false);
    });

    test("the corners of a window on a monitor that does not start at 0,0", () => {
        const second = Object.assign({}, monitor, { id: 1, x: 3440 });
        const w = win("w", [3470, 74], [1674, 1336], { monitor: 1 });
        expect(F.layout([w], second, context({ selected: "w" }), measure)[0].box).toEqual({ x: 28, y: 72, w: 1678, h: 1340 });
    });
});
