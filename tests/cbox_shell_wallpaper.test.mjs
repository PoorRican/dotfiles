import { describe, expect, test } from "bun:test";

import * as Art from "../configs/quickshell/cbox/wallpaper/art.mjs";

const gold = { bg: "#1e1d1a", bgAlt: "#2a2823", edge: "#3a3730", fg: "#c2c2b0", muted: "#6c6858", accent: "#ffbf00", accentDim: "#9d7122", urgent: "#aa4450" };
const teal = { bg: "#2b2c2b", bgAlt: "#353836", edge: "#595b5b", fg: "#fdf6e3", muted: "#8b93a7", accent: "#16a085", accentDim: "#0f6b59", urgent: "#e5201d" };

// What Qt's SVG loader cannot draw (it ignores clipPath and has no filters or masks), and what a
// bitmap-free design must not contain.
const FORBIDDEN = /<(clipPath|mask|filter|pattern|text|image|use|style|foreignObject|script)\b/;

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
