import { describe, expect, test } from "bun:test";

import * as G from "../configs/quickshell/cbox/deco/geometry.mjs";

const square = { tl: 0, tr: 0, br: 0, bl: 0 };

function area(poly) {
    let a = 0;
    for (let i = 0; i < poly.length; ++i) {
        const p = poly[i];
        const q = poly[(i + 1) % poly.length];
        a += p[0] * q[1] - q[0] * p[1];
    }
    return a / 2;
}

function contains(convex, point) {
    for (let i = 0; i < convex.length; ++i) {
        const p = convex[i];
        const q = convex[(i + 1) % convex.length];
        const cross = (q[0] - p[0]) * (point[1] - p[1]) - (q[1] - p[1]) * (point[0] - p[0]);
        if (cross < -1e-6)
            return false;
    }
    return true;
}

describe("outline", () => {
    test("is the box when nothing is cut", () => {
        const o = G.outline(100, 50, square, false, 0);
        expect(o.points).toEqual([[0, 0], [100, 0], [100, 50], [0, 50]]);
        expect(o.sides).toEqual(["top", "right", "bottom", "left"]);
    });

    test("cuts every corner at 45 degrees, clockwise from the top-left", () => {
        const o = G.outline(100, 50, { tl: 16, tr: 16, br: 16, bl: 16 }, false, 0);
        expect(o.points).toEqual([[0, 16], [16, 0], [84, 0], [100, 16], [100, 34], [84, 50], [16, 50], [0, 34]]);
        expect(o.sides).toEqual(["cut", "top", "cut", "right", "cut", "bottom", "cut", "left"]);
    });

    test("keeps attached corners square", () => {
        const o = G.outline(100, 50, { tl: 0, tr: 0, br: 16, bl: 16 }, false, 0);
        expect(o.points[0]).toEqual([0, 0]);
        expect(o.points[1]).toEqual([100, 0]);
        expect(o.points.length).toBe(6);
    });

    test("draws the stair like the mockup's notch(): two 4 px steps per 8 px cut", () => {
        const o = G.outline(64, 30, { tl: 8, tr: 8, br: 8, bl: 8 }, true, 2);
        expect(o.points).toEqual([
            [0, 8], [4, 8], [4, 4], [8, 4], [8, 0],
            [56, 0], [56, 4], [60, 4], [60, 8], [64, 8],
            [64, 22], [60, 22], [60, 26], [56, 26], [56, 30],
            [8, 30], [8, 26], [4, 26], [4, 22], [0, 22]
        ]);
        expect(o.sides[4]).toBe("top");
        expect(o.sides[9]).toBe("right");
        expect(o.sides[14]).toBe("bottom");
        expect(o.sides[19]).toBe("left");
        expect(o.sides[0]).toBe("cut");
    });

    test("a one-step stair is a single notch", () => {
        const o = G.outline(16, 16, { tl: 4, tr: 4, br: 4, bl: 4 }, true, 1);
        expect(o.points.slice(0, 3)).toEqual([[0, 4], [4, 4], [4, 0]]);
    });

    test("cuts that meet do not leave repeated points", () => {
        const o = G.outline(32, 16, { tl: 8, tr: 8, br: 8, bl: 8 }, false, 0);
        for (let i = 0; i < o.points.length; ++i) {
            const p = o.points[i];
            const q = o.points[(i + 1) % o.points.length];
            expect(Math.hypot(p[0] - q[0], p[1] - q[1])).toBeGreaterThan(0);
        }
    });
});

describe("inset", () => {
    test("moves a box in by d on every side", () => {
        const p = G.inset([[0, 0], [100, 0], [100, 50], [0, 50]], 2);
        expect(p).toEqual([[2, 2], [98, 2], [98, 48], [2, 48]]);
    });

    test("negative d grows it", () => {
        const p = G.inset([[0, 0], [10, 0], [10, 10], [0, 10]], -3);
        expect(p).toEqual([[-3, -3], [13, -3], [13, 13], [-3, 13]]);
    });

    test("a cut shrinks by (2 - sqrt 2) d per corner", () => {
        const o = G.outline(100, 100, { tl: 16, tr: 16, br: 16, bl: 16 }, false, 0);
        const p = G.inset(o.points, 6.5);
        const leg = 16 - 6.5 * (2 - Math.SQRT2);
        expect(p[0][0]).toBeCloseTo(6.5, 9);
        expect(p[0][1]).toBeCloseTo(6.5 + leg, 9);
        expect(p[1][0]).toBeCloseTo(6.5 + leg, 9);
        expect(p[1][1]).toBeCloseTo(6.5, 9);
    });

    test("a stair offset by whole pixels stays on whole pixels", () => {
        const o = G.outline(64, 30, { tl: 8, tr: 8, br: 8, bl: 8 }, true, 2);
        for (const d of [1, 2]) {
            for (const p of G.inset(o.points, d)) {
                expect(Number.isInteger(p[0])).toBe(true);
                expect(Number.isInteger(p[1])).toBe(true);
            }
        }
    });
});

describe("ring and band", () => {
    test("a ring has the area between the two insets and a hole wound the other way", () => {
        const pts = [[0, 0], [100, 0], [100, 50], [0, 50]];
        const [outer, hole] = G.ring(pts, 0, 1);
        expect(area(outer)).toBe(5000);
        expect(area(hole)).toBe(-98 * 48);
    });

    test("the primary pair is 2 px, a 3 px gap and 1 px, below a 1 px rim", () => {
        const pts = [[0, 0], [100, 0], [100, 60], [0, 60]];
        const thick = G.ring(pts, 1, 3);
        const thin = G.ring(pts, 6, 7);
        expect(thick[0][0]).toEqual([1, 1]);
        expect(thick[1].slice().reverse()[0]).toEqual([3, 3]);
        expect(thin[0][0]).toEqual([6, 6]);
        expect(thin[1].slice().reverse()[0]).toEqual([7, 7]);
    });

    test("skipping the top edge leaves one open band with square ends", () => {
        const o = G.outline(100, 50, { tl: 0, tr: 0, br: 16, bl: 16 }, false, 0);
        const polygons = G.band(o, 0, 1, ["top"]);
        expect(polygons.length).toBe(1);
        const ys = polygons[0].map(p => p[1]);
        expect(Math.min(...ys)).toBe(0);
        // the end faces lie on y = 0: x from 99 to 100 on the right, 0 to 1 on the left
        const top = polygons[0].filter(p => p[1] === 0).map(p => p[0]).sort((a, b) => a - b);
        expect(top).toEqual([0, 1, 99, 100]);
    });

    test("skipping nothing gives the closed ring", () => {
        const o = G.outline(40, 40, { tl: 8, tr: 8, br: 8, bl: 8 }, false, 0);
        expect(G.band(o, 0, 1, []).length).toBe(2);
    });

    test("skipping every edge leaves nothing", () => {
        const o = G.outline(40, 40, square, false, 0);
        expect(G.band(o, 0, 1, ["top", "right", "bottom", "left"])).toEqual([]);
    });

    test("opposite skipped edges leave two bands", () => {
        const o = G.outline(40, 40, square, false, 0);
        expect(G.band(o, 0, 1, ["top", "bottom"]).length).toBe(2);
    });
});

describe("edges", () => {
    test("splits the words of an attached string", () => {
        expect(G.edges("top right")).toEqual(["top", "right"]);
        expect(G.edges("  bottom ")).toEqual(["bottom"]);
        expect(G.edges("")).toEqual([]);
        expect(G.edges("crown drop")).toEqual(["crown", "drop"]);
    });
});

describe("barOutline", () => {
    const crown = { outerHalf: 230, innerHalf: 180, step: 8, depth: 16 };

    test("is a rectangle with the crown stepped out of its lower edge", () => {
        const o = G.barOutline(1000, 44, crown, 16, [{ kind: "crown" }]);
        expect(o.points[0]).toEqual([0, 0]);
        expect(o.points[1]).toEqual([1000, 0]);
        expect(o.points[2]).toEqual([1000, 44]);
        expect(o.points.length).toBe(12);
        const ys = o.points.map(p => p[1]);
        expect(Math.max(...ys)).toBe(60);
        expect(o.sides.length).toBe(o.points.length);
        expect(area(o.points)).toBeGreaterThan(1000 * 44);
        expect(o.sides.filter(s => s === "crown").length).toBe(7);
    });

    test("hangs a drop-down and a calendar from the same polygon", () => {
        const o = G.barOutline(1000, 44, crown, 16, [{ kind: "drop", x0: 700, x1: 900, bottom: 200 }, { kind: "shaft", bottom: 400 }]);
        const ys = o.points.map(p => p[1]);
        expect(Math.max(...ys)).toBe(400);
        expect(o.points.some(p => p[0] === 700 && p[1] === 184)).toBe(true);
        expect(o.points.some(p => p[0] === 716 && p[1] === 200)).toBe(true);
        expect(o.sides.indexOf("left")).toBe(o.sides.length - 1);
        // simple and clockwise
        expect(area(o.points)).toBeGreaterThan(0);
    });

    test("a band that skips everything but the crown is one open run", () => {
        const o = G.barOutline(1000, 44, crown, 16, [{ kind: "crown" }]);
        const polygons = G.band(o, 0, 1, ["top", "right", "left", "bar"]);
        expect(polygons.length).toBe(1);
    });
});

describe("shadow", () => {
    test("the normal CDF is right at the usual points", () => {
        expect(G.normalCdf(0)).toBeCloseTo(0.5, 6);
        expect(G.normalCdf(1)).toBeCloseTo(0.8413447, 5);
        expect(G.normalCdf(-1)).toBeCloseTo(0.1586553, 5);
        expect(G.normalCdf(3)).toBeCloseTo(0.9986501, 5);
    });

    test("reach follows the offset", () => {
        expect(G.shadowReach(34, 10, 16)).toEqual({ left: 69, right: 89, top: 63, bottom: 95 });
        expect(G.shadowReach(16, 0, 10)).toEqual({ left: 37, right: 37, top: 27, bottom: 47 });
    });

    test("every layer contains the box and the layers stack into the falloff", () => {
        const cuts = { tl: 16, tr: 16, br: 16, bl: 16 };
        const w = 560;
        const h = 700;
        const { layers, peak } = G.shadowLayers(w, h, cuts, 34, 10, 16, 0.62, 12, 100, 100);
        expect(layers.length).toBe(12);
        const box = G.outline(w, h, cuts, false, 0).points.map(p => [p[0] + 100, p[1] + 100]);
        let seen = 0;
        for (const layer of layers) {
            const [outer, hole] = layer.polygons;
            expect(layer.alpha).toBeGreaterThanOrEqual(0);
            for (const p of box)
                expect(contains(outer, p)).toBe(true);
            expect(area(hole)).toBeLessThan(0);
            expect(area(outer)).toBeGreaterThan(0);
            seen = 1 - (1 - seen) * (1 - layer.alpha);
        }
        // innermost total alpha is the falloff at the box edge: well under the glass tint (0.78)
        expect(seen).toBeLessThan(0.45);
        expect(seen).toBeGreaterThan(0.25);
        expect(peak).toBeLessThan(0.45);
        // outer layers are larger
        expect(area(layers[0].polygons[0])).toBeGreaterThan(area(layers[11].polygons[0]));
    });

    test("with no offset the shadow is symmetric", () => {
        const { layers } = G.shadowLayers(200, 100, square, 16, 0, 0, 0.5, 8, 50, 50);
        const outer = layers[0].polygons[0];
        const xs = outer.map(p => p[0]);
        const ys = outer.map(p => p[1]);
        expect(50 - Math.min(...xs)).toBeCloseTo(Math.max(...xs) - 250, 9);
        expect(50 - Math.min(...ys)).toBeCloseTo(Math.max(...ys) - 150, 9);
        expect(50 - Math.min(...xs)).toBe(Math.ceil(2.3 * 16));
    });
});

describe("drawings", () => {
    test("a chevron is a band around the two-leg centre line", () => {
        const c = G.chevron(1, 0, 5, 10, 1, "right");
        const xs = c.map(p => p[0]);
        // the back ends are square to the legs, so they reach 1 - 0.5 sin 45 behind the centre line
        expect(Math.min(...xs)).toBeCloseTo(1 - 0.5 * Math.SQRT1_2, 6);
        // the tip reaches 5 + the mitre of a 90 degree turn of a 1 px line
        expect(Math.max(...xs)).toBeCloseTo(1 + 5 + Math.SQRT1_2, 6);
        expect(c.length).toBe(6);
    });

    test("a frieze has one chevron per step", () => {
        const f = G.frieze(26, 10, 10, 1, "left");
        expect(f.length).toBe(26);
    });

    test("a ray is a thin quad along its angle", () => {
        const r = G.ray(100, 0, 20, 84, 270, 1.2);
        for (const p of r) {
            expect(p[1]).toBeGreaterThanOrEqual(20 - 1e-9);
            expect(p[1]).toBeLessThanOrEqual(84 + 1e-9);
            expect(Math.abs(p[0] - 100)).toBeCloseTo(0.6, 9);
        }
    });

    test("the sunburst fans 29 rays below the horizon, alternating long and short", () => {
        const r = G.rays(0, 0, 20, 84, 60, 6, 1.2);
        expect(r.length).toBe(29);
        const reach = q => Math.max(...q.map(p => Math.hypot(p[0], p[1])));
        expect(reach(r[0])).toBeLessThan(reach(r[1]));
        expect(reach(r[1])).toBeGreaterThan(reach(r[2]));
    });

    test("the skyline is one clockwise silhouette of the right size with spire and flutes", () => {
        const s = G.skyline(1);
        expect(s.width).toBe(472);
        expect(s.height).toBe(520);
        expect(area(s.silhouette)).toBeGreaterThan(0);
        const ys = s.silhouette.map(p => p[1]);
        expect(Math.min(...ys)).toBeCloseTo(520 - 436, 9);
        expect(Math.max(...ys)).toBe(520);
        expect(s.spire[1]).toEqual([236, 0]);
        expect(s.flutes.length).toBe(14);
        const half = G.skyline(0.5);
        expect(half.width).toBe(236);
    });

    test("the memory icon is a housing ring, three chips and five pins", () => {
        const m = G.memoryIcon();
        expect(m.width).toBe(20);
        expect(m.height).toBe(16);
        expect(m.polygons.length).toBe(2 + 3 + 5);
    });
});

describe("more shadow and arcs", () => {
    test("the shadow of a polygon contains the polygon in every layer", () => {
        const pts = G.outline(300, 44, { tl: 0, tr: 0, br: 16, bl: 16 }, false, 0).points;
        const { layers, peak } = G.outlineShadow(pts, 16, 0.5, 10, 40, 40);
        expect(layers.length).toBe(10);
        expect(peak).toBeCloseTo(0.25, 9);
        for (const layer of layers) {
            expect(layer.alpha).toBeGreaterThanOrEqual(0);
            const [outer] = layer.polygons;
            for (const p of pts)
                expect(contains(outer, [p[0] + 40, p[1] + 40])).toBe(true);
        }
    });

    test("a half disc stays above its horizon", () => {
        const d = G.halfDisc(10, 0, 8, 32);
        expect(d.length).toBe(33);
        expect(Math.max(...d.map(p => p[1]))).toBeCloseTo(0, 9);
        expect(Math.min(...d.map(p => p[1]))).toBeCloseTo(-8, 9);
        expect(d[0][0]).toBeCloseTo(2, 9);
        expect(d[32][0]).toBeCloseTo(18, 9);
    });

    test("a half ring is the area between two half discs", () => {
        const r = G.halfRing(0, 0, 21, 22, 64);
        expect(r.length).toBe(130);
        expect(Math.abs(area(r))).toBeCloseTo(Math.PI * (22 * 22 - 21 * 21) / 2, 1);
    });

    test("scaling multiplies every coordinate", () => {
        expect(G.scaled([[[1, 2], [3, 4]]], 2)).toEqual([[[2, 4], [6, 8]]]);
    });
});
