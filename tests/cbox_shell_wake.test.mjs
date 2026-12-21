import { describe, expect, test } from "bun:test";

import * as W from "../configs/quickshell/cbox/wake/wake.mjs";
import * as G from "../configs/quickshell/cbox/deco/geometry.mjs";

const MINUTE = 60000;

describe("countdown", () => {
    test("minutes and seconds under an hour, hours from an hour", () => {
        expect(W.countdown(0)).toBe("0:00");
        expect(W.countdown(247)).toBe("4:07");
        expect(W.countdown(3599)).toBe("59:59");
        expect(W.countdown(3600)).toBe("1:00:00");
        expect(W.countdown(12 * 3600 + 34 * 60 + 56)).toBe("12:34:56");
    });
});

describe("secondsLeft", () => {
    test("a tick a little early or late still shows each second once", () => {
        const started = 1_700_000_000_000;
        const until = W.endOf(started, 15);
        const shown = [];
        for (let k = 1; k <= 5; ++k)
            shown.push(W.secondsLeft(until, started + k * 1000 + (k % 2 === 0 ? -45 : 45)));
        expect(shown).toEqual([899, 898, 897, 896, 895]);
    });

    test("is never below zero once the end has passed", () => {
        expect(W.secondsLeft(1000, 90_000)).toBe(0);
    });
});

describe("session ends", () => {
    test("no limit has no end, and a session is at most a day", () => {
        expect(W.endOf(5000, 0)).toBe(0);
        expect(W.endOf(5000, 15)).toBe(5000 + 15 * MINUTE);
        expect(W.endOf(5000, 10 * 24 * 60)).toBe(5000 + W.MAX_MINUTES * MINUTE);
    });

    test("extending moves the end, stops a day from now, and leaves no limit alone", () => {
        const now = 1_000_000;
        expect(W.extended(now + 10 * MINUTE, now, 15)).toBe(now + 25 * MINUTE);
        expect(W.extended(now + 23 * 60 * MINUTE, now, 120)).toBe(now + W.MAX_MINUTES * MINUTE);
        expect(W.extended(0, now, 15)).toBe(0);
    });

    test("an end that has passed is extended from now", () => {
        const now = 1_000_000;
        expect(W.extended(now - 5 * MINUTE, now, 15)).toBe(now + 15 * MINUTE);
    });
});

describe("dayOffset", () => {
    test("counts calendar days, across midnight", () => {
        const evening = new Date(2026, 11, 21, 23, 30).getTime();
        expect(W.dayOffset(new Date(2026, 11, 21, 23, 59).getTime(), evening)).toBe(0);
        expect(W.dayOffset(new Date(2026, 11, 22, 0, 15).getTime(), evening)).toBe(1);
        expect(W.dayOffset(new Date(2026, 11, 20, 9, 0).getTime(), evening)).toBe(-1);
    });

    test("a short day (daylight saving) is still one day", () => {
        const before = new Date(2026, 2, 7, 22, 0).getTime();
        expect(W.dayOffset(new Date(2026, 2, 9, 1, 0).getTime(), before)).toBe(2);
        const late = new Date(2026, 2, 28, 23, 50).getTime();
        expect(W.dayOffset(new Date(2026, 2, 29, 23, 10).getTime(), late)).toBe(1);
    });
});

describe("durationLabel", () => {
    test("names minutes, hours and no limit", () => {
        expect(W.durationLabel(15)).toBe("15 min");
        expect(W.durationLabel(60)).toBe("1 h");
        expect(W.durationLabel(90)).toBe("1 h 30");
        expect(W.durationLabel(0)).toBe("no limit");
    });
});

describe("the pill", () => {
    const signedArea = poly => poly.reduce((a, p, i) => {
        const q = poly[(i + 1) % poly.length];
        return a + p[0] * q[1] - q[0] * p[1];
    }, 0) / 2;

    for (const full of [false, true]) {
        test((full ? "full" : "empty") + ": inside its 16 x 16 box, rising to the right", () => {
            const pill = G.pillIcon(full);
            expect(pill.width).toBe(16);
            expect(pill.height).toBe(16);
            const points = pill.polygons.flat();
            for (const [x, y] of points) {
                expect(x).toBeGreaterThanOrEqual(0);
                expect(x).toBeLessThanOrEqual(16);
                expect(y).toBeGreaterThanOrEqual(0);
                expect(y).toBeLessThanOrEqual(16);
            }
            // The end farthest right is the highest one.
            const right = points.reduce((a, b) => (b[0] > a[0] ? b : a));
            expect(right[1]).toBeLessThan(8);
        });
    }

    test("empty: the ring's hole is wound against the outline and the split with it", () => {
        const [outer, inner, split] = G.pillIcon(false).polygons;
        expect(Math.sign(signedArea(inner))).toBe(-Math.sign(signedArea(outer)));
        expect(Math.sign(signedArea(split))).toBe(Math.sign(signedArea(outer)));
    });

    test("full: two halves of equal area, wound alike", () => {
        const [a, b] = G.pillIcon(true).polygons;
        expect(signedArea(a)).toBeCloseTo(signedArea(b), 9);
    });
});
