import { describe, expect, test } from "bun:test";

import * as Art from "../configs/quickshell/cbox/wallpaper/art.mjs";
import { fixed, n1, op } from "../configs/quickshell/cbox/wallpaper/ink.mjs";

const gold = { bg: "#1e1d1a", bgAlt: "#2a2823", edge: "#3a3730", fg: "#c2c2b0", muted: "#6c6858", accent: "#ffbf00", accentDim: "#9d7122", urgent: "#aa4450" };
const teal = { bg: "#2b2c2b", bgAlt: "#353836", edge: "#595b5b", fg: "#fdf6e3", muted: "#8b93a7", accent: "#16a085", accentDim: "#0f6b59", urgent: "#e5201d" };

// What Qt's SVG loader cannot draw (it ignores clipPath and has no filters or masks), and what a
// bitmap-free design must not contain.
const FORBIDDEN = /<(clipPath|mask|filter|pattern|text|image|use|style|foreignObject|script)\b/;

// A model of what Qt's SVG parser takes from this generator, strict where Qt is lenient (it would take
// an exponent, but the generator never writes one). Qt answers anything else in a path with
// "qt.svg: Invalid path data; path truncated", and the rest of that path is not drawn. Returns the
// problems found in an SVG text; none means every number and path token is one Qt reads.
const DECIMAL = /^-?\d+(\.\d+)?$/;
const ARITY = { M: 2, L: 2, h: 1, v: 1, A: 7, a: 7, Z: 0 };

function pathProblems(d) {
    const out = [];
    const toks = [...d.matchAll(/([A-Za-z])|(-?\d+(?:\.\d+)?)|(\s+)|(.)/g)];
    if (toks.length === 0 || toks[0][1] !== "M")
        out.push("path does not start with M");
    let cmd = null, args = [];
    const flush = () => {
        if (cmd === null)
            return;
        const n = ARITY[cmd];
        if (n === 0 ? args.length !== 0 : args.length === 0 || args.length % n !== 0)
            out.push("command " + cmd + " has " + args.length + " numbers");
        if (cmd === "A" || cmd === "a")
            for (let i = 3; i < args.length; i += 7)
                for (const f of [args[i], args[i + 1]])
                    if (f !== "0" && f !== "1")
                        out.push("arc flag " + f);
    };
    for (const t of toks) {
        if (t[1] !== undefined) {
            flush();
            cmd = t[1];
            args = [];
            if (!(cmd in ARITY))
                out.push("unknown command " + cmd);
        } else if (t[2] !== undefined) {
            if (!/^-?\d+(\.\d)?$/.test(t[2]))
                out.push("more than one decimal in " + t[2]);
            args.push(t[2]);
        } else if (t[4] !== undefined) {
            out.push("stray " + JSON.stringify(t[4]));
        }
    }
    flush();
    return out;
}

function svgProblems(text) {
    const out = [];
    for (const m of text.matchAll(/ d="([^"]*)"/g))
        for (const p of pathProblems(m[1]))
            out.push("d: " + p);
    const NUMERIC = new Set(["x", "y", "cx", "cy", "r", "x1", "y1", "x2", "y2", "width", "height", "stroke-width", "stroke-opacity", "fill-opacity", "stop-opacity", "offset"]);
    const ids = new Set([...text.matchAll(/ id="([^"]*)"/g)].map(m => m[1]));
    for (const m of text.matchAll(/ ([A-Za-z-]+)="([^"]*)"/g)) {
        const [, name, value] = m;
        if (name === "d")
            continue;
        if (NUMERIC.has(name) && !DECIMAL.test(value))
            out.push(name + "=" + value);
        else if (name === "viewBox" && !/^-?\d+(\.\d)? 0 \d+(\.\d)? \d+$/.test(value))
            out.push("viewBox=" + value);
        else if (name === "stroke-dasharray" && !/^\d+(\.\d+)?( \d+(\.\d+)?)*$/.test(value))
            out.push("dash " + value);
        else if (["fill", "stroke", "stop-color"].includes(name)) {
            const ref = /^url\(#(g\d+)\)$/.exec(value);
            if (ref ? !ids.has(ref[1]) : !/^(#[0-9a-f]{6}|none)$/.test(value))
                out.push(name + "=" + value);
        }
    }
    if (/NaN|Infinity|undefined/.test(text))
        out.push("NaN, Infinity or undefined in the text");
    return out;
}

const SIZES = [[3440, 1440], [1920, 1080], [2560, 1600], [4300, 1800], [5120, 2160], [6880, 2880], [1366, 768], [16, 16], [3440, 16], [16, 1440]];

describe("choices", () => {
    test("offer none and every design", () => {
        expect(Art.CHOICES[0]).toBe("none");
        expect(Art.CHOICES.slice(1)).toEqual(Art.NAMES);
        expect(Art.NAMES.length).toBe(3);
    });

    test("an unknown name is an error", () => {
        expect(() => Art.svg("none", gold, 800, 400)).toThrow();
    });
});

describe.each(Art.NAMES)("%s", name => {
    test("is the same text for the same inputs", () => {
        expect(Art.svg(name, gold, 3440, 1440)).toBe(Art.svg(name, gold, 3440, 1440));
    });

    test("is one SVG document with no feature Qt lacks", () => {
        const text = Art.svg(name, gold, 3440, 1440);
        expect(text.startsWith("<svg ")).toBe(true);
        expect(text.endsWith("</svg>")).toBe(true);
        expect(text).not.toMatch(FORBIDDEN);
        expect(text).not.toMatch(/NaN|undefined|Infinity/);
        expect((text.match(/<svg/g) || []).length).toBe(1);
        // batched paths: a few dozen elements, not one per line
        expect((text.match(/<path /g) || []).length).toBeLessThan(120);
        expect(text.length).toBeLessThan(120 * 1024);
    });

    test("is centred on the axis and follows the screen's aspect ratio", () => {
        for (const [w, h] of [[3440, 1440], [1920, 1080], [2560, 1600]]) {
            const m = /viewBox="(\S+) 0 (\S+) 1440"/.exec(Art.svg(name, gold, w, h));
            expect(m).not.toBeNull();
            const x = parseFloat(m[1]), width = parseFloat(m[2]);
            expect(x).toBeCloseTo(-width / 2, 0);
            expect(width).toBeCloseTo(1440 * w / h, 0);
        }
    });

    test("is drawn from the palette it is given", () => {
        const g = Art.svg(name, gold, 3440, 1440);
        const t = Art.svg(name, teal, 3440, 1440);
        expect(g).toContain(gold.accent);
        expect(g).not.toContain(teal.accent);
        expect(t).toContain(teal.accent);
        expect(t).not.toContain(gold.accent);
    });

    test("starts on the ground colour and keeps the bar strip flat", () => {
        const text = Art.svg(name, gold, 3440, 1440);
        const ground = Art.ground(gold);
        expect(text).toContain('fill="' + ground + '"');
        // the last full-width gradient rectangle is the bar strip: ground colour, fully opaque at the top
        const rects = [...text.matchAll(/<rect x="\S+" y="0" width="\S+" height="130" fill="url\(#(g\d+)\)"\/>/g)];
        expect(rects.length).toBe(1);
        const grad = new RegExp('<linearGradient id="' + rects[0][1] + '"[^>]*>(.*?)</linearGradient>').exec(text);
        expect(grad).not.toBeNull();
        expect(grad[1]).toContain('stop-color="' + ground + '" stop-opacity="1"');
    });
});

describe("what Qt's SVG parser reads", () => {
    test("the checker flags what Qt would truncate a path at", () => {
        for (const bad of ["M1e-7 0L5 5", "M NaN 1", "M1 2L3", "M1 2X3 4", "M1 2a5 5 0 2 0 1 1", "M1 2 3", "L1 2", "M1.25 2", "M1 2L3,4", "M1 2Infinity", "M1 2h"])
            expect(pathProblems(bad)).not.toEqual([]);
        for (const good of ["M12.5 3L-4 0.5Z", "M10 20a7 7 0 1 0 14 0a7 7 0 1 0 -14 0Z", "M0 0A5 5 0 0 1 10 0L3 4M1 1h3v-2h-3Z"])
            expect(pathProblems(good)).toEqual([]);
        expect(svgProblems('<svg><path d="M1 2L3 4" stroke="url(#g9)"/></svg>')).not.toEqual([]);
        expect(svgProblems('<svg><rect x="1e-7"/></svg>')).not.toEqual([]);
    });

    describe.each(Art.NAMES)("%s", name => {
        for (const [label, pal] of [["solid-gold", gold], ["sourcerer", teal]]) {
            test("writes only numbers and path tokens Qt reads, " + label + ", at every size", () => {
                for (const [w, h] of SIZES)
                    expect(svgProblems(Art.svg(name, pal, w, h))).toEqual([]);
            });
        }

        test("keeps to that for sizes it is not asked for either", () => {
            let seed = 7;
            const rnd = () => (seed = (seed * 1664525 + 1013904223) >>> 0) / 4294967296;
            for (let i = 0; i < 40; ++i)
                expect(svgProblems(Art.svg(name, i % 2 ? gold : teal, 16 + Math.floor(rnd() * 8000), 16 + Math.floor(rnd() * 4000)))).toEqual([]);
        });

        test("never writes NaN for a size that is not a size", () => {
            // a layer has no size until the compositor configures it; what a caller makes of that must not reach the paths
            for (const [w, h] of [[0, 0], [NaN, NaN], [3440, 0], [0, 1440], [Infinity, 1440], [3440, -Infinity], [-5, 100], [undefined, undefined], [null, null], ["3440", "1440"], ["x", "y"], [1, 1], [1e9, 1e9]]) {
                const text = Art.svg(name, gold, w, h);
                expect(svgProblems(text)).toEqual([]);
                const m = /^<svg [^>]*width="(\d+)" height="(\d+)"/.exec(text);
                expect(m).not.toBeNull();
                for (const side of [+m[1], +m[2]]) {
                    expect(side).toBeGreaterThanOrEqual(Art.MIN_SIZE);
                    expect(side).toBeLessThanOrEqual(Art.MAX_SIZE);
                }
            }
        });

        test("leaves a real size as it is", () => {
            expect(Art.svg(name, gold, 3440, 1440)).toContain('width="3440" height="1440"');
            expect(Art.svg(name, gold, "1920", 1080.4)).toContain('width="1920" height="1080"');
        });

        test("maps a size onto the limits as documented", () => {
            // [asked for, side written]: numeric strings count; NaN, text, undefined, null, 0 and -Infinity give the
            // minimum; +Infinity and anything above the limit give the maximum
            const cases = [[1920, 1920], ["1920", 1920], ["1e3", 1000], [1919.6, 1920], [16, 16], [15, 16], [0, 16], [null, 16], [undefined, 16], [NaN, 16], ["x", 16], [-Infinity, 16],
                [16384, 16384], [16385, 16384], [1e9, 16384], [Infinity, 16384]];
            expect(Art.MIN_SIZE).toBe(16);
            expect(Art.MAX_SIZE).toBe(16384);
            for (const [asked, written] of cases)
                expect(Art.svg(name, gold, asked, 1440)).toContain('width="' + written + '" height="1440"');
        });
    });

    test("a colour that is not #rrggbb is an error, not text", () => {
        expect(() => Art.svg("circuit", { ...gold, accent: "gold" }, 800, 400)).toThrow();
        expect(() => Art.svg("circuit", { ...gold, edge: undefined }, 800, 400)).toThrow();
        expect(() => Art.svg("circuit", { ...gold, bg: "#1e1d1a80" }, 800, 400)).toThrow();
        expect(() => Art.svg("constructor", gold, 800, 400)).toThrow();
    });

    test("numbers are written with fixed decimals and never in exponent notation", () => {
        expect(n1(1e-7)).toBe("0");
        expect(n1(-1e-7)).toBe("0");
        expect(n1(12.34)).toBe("12.3");
        expect(n1(-0.04)).toBe("0");
        expect(n1(3)).toBe("3");
        expect(n1(1e14)).toBe("100000000000000");
        expect(op(1e-9)).toBe("0");
        expect(op(0.4567)).toBe("0.457");
        expect(op(7)).toBe("1");
        expect(fixed(2, 2)).toBe("2");
        expect(fixed(1.5, 2)).toBe("1.5");
        for (const v of [NaN, Infinity, -Infinity, 1e15, 1e21, undefined, null, "1"])
            expect(() => fixed(v, 1)).toThrow();
        expect(() => n1(NaN)).toThrow();
    });
});
