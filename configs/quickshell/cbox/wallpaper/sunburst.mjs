// sunburst: a data dial around the crown's half-sun.
import { CROWN, HEIGHT, quietZone, vignette } from "./ink.mjs";

export function sunburst(ink, c, hw) {
    const g = c.gain;
    const sx = 0, sy = CROWN;
    const PI = Math.PI;
    const P = (r, a) => [sx + r * Math.cos(a), sy + r * Math.sin(a)];
    const rad = d => PI * d / 180;

    const R = [100, 168, 250, 372, 540, 780, 1120, 1600, 2300];     // ring radii
    const fadeLine = ink.paint("radial", [sx, sy, 1800], [[0, c.dim, 1], [0.35, c.dim, 0.8], [0.75, c.dim, 0.4], [1, c.dim, 0.12]]);
    const fadeBlade = ink.paint("radial", [sx, sy, 1800], [[0, c.dim, 0.16 * g], [0.3, c.dim, 0.09 * g], [0.8, c.dim, 0.035 * g], [1, c.dim, 0]]);
    const fadeHot = ink.paint("radial", [sx, sy, 1800], [[0, c.hot, 1], [0.4, c.hot, 0.75], [1, c.hot, 0.25]]);

    ink.glow(sx, sy, 800, c.hot, 0.11 * g, 95);

    // the sun: a disc under the crown's half-sun
    ink.wedge({ f: c.hot, fo: 0.06 * g, z: -30 }, sx, sy, 0, R[0] - 4, 0, PI);
    ink.arc({ s: c.hot, w: 1, o: 0.5, z: 15 }, sx, sy, R[0] - 4, 0, PI);

    // blades: alternate 5 degree sectors, a flat tone the glass can refract; the phase flips at two
    // rings, which makes three terraces
    const phase = [0, 0, 0, 0, 1, 1, 0, 0];
    for (let i = 0; i < phase.length; ++i)
        for (let k = phase[i]; k < 36; k += 2)
            ink.wedge({ f: fadeBlade, z: -40 }, sx, sy, R[i], R[i + 1], rad(5 * k), rad(5 * k + 5));

    // hairline rays: 2.5 degrees to ring 4, 1.25 to ring 6, 0.625 beyond; each ray starts where its pitch begins
    const pitches = [[R[0], 2.5], [R[4], 1.25], [R[6], 0.625]];
    for (let i = 0; i < pitches.length; ++i) {
        const [r0, step] = pitches[i];
        const n = Math.round(180 / step);
        for (let k = 1; k < n; ++k) {
            const a = rad(step * k);
            if (i > 0 && k % 2 === 0)
                continue;        // already drawn by the coarser pitch
            const edge = (k * step) % 5 === 0;
            const [x0, y0] = P(r0, a), [x1, y1] = P(2400, a);
            ink.line({ s: fadeLine, w: 1, o: Math.min(1, (edge ? 0.7 : 0.4) * g), z: 20 }, x0, y0, x1, y1);
        }
    }
    ink.line({ s: fadeHot, w: 1, o: 0.9, z: 22 }, 0.5, sy + 40, 0.5, HEIGHT);

    // rings: every ring thin; three of them tripled (setback lines), two drawn as dashed orbits
    R.forEach((r, i) => {
        ink.arc({ s: fadeLine, w: 1, o: Math.min(1, 0.7 * g), z: 12 }, sx, sy, r, 0, PI);
        if (i === 3 || i === 5 || i === 7) {
            ink.arc({ s: fadeLine, w: 1, o: Math.min(1, 0.45 * g), z: 12 }, sx, sy, r + 6, 0, PI);
            ink.arc({ s: fadeLine, w: 1, o: Math.min(1, 0.3 * g), z: 12 }, sx, sy, r + 12, 0, PI);
        }
    });
    for (const r of [R[2] + 26, R[4] + 36, R[6] + 40])
        ink.arc({ s: fadeLine, w: 1, o: Math.min(1, 0.6 * g), da: "1.5 7", z: 12 }, sx, sy, r, 0, PI);

    // heavy gauge segments on a few rings: HUD arcs
    const gauge = [[2, 38, 142, 3], [3, 20, 70, 3], [3, 110, 160, 3], [5, 52, 128, 3], [6, 8, 34, 3], [6, 146, 172, 3], [7, 66, 114, 3], [4, 78, 102, 4]];
    for (const [ri, a0, a1, w] of gauge)
        ink.arc({ s: fadeHot, w, o: Math.min(1, 0.5 * g), cap: "butt", z: 14 }, sx, sy, R[ri] - 4, rad(a0), rad(a1));

    // dial scales: ticks on the inside of three rings, long every fifth
    for (const [ri, step] of [[3, 1.5], [5, 1], [7, 0.5]]) {
        const r = R[ri];
        const n = Math.round(180 / step);
        for (let k = 1; k < n; ++k) {
            const a = rad(step * k);
            const major = k % 10 === 0, mid = k % 5 === 0;
            const len = major ? 16 : mid ? 10 : 5;
            const [x0, y0] = P(r - 1, a), [x1, y1] = P(r - 1 - len, a);
            ink.line({ s: fadeLine, w: 1, o: Math.min(1, (major ? 0.8 : 0.5) * g), z: 30 }, x0, y0, x1, y1);
        }
    }

    // nodes: on the axis at three rings, the others scattered on ring crossings
    const nodes = [[1, 90, 1], [3, 90, 1], [5, 90, 1], [2, 41, 0], [4, 142, 0], [4, 62, 0], [6, 118, 0], [5, 26, 0], [7, 101, 0]];
    for (const [ri, deg, axis] of nodes) {
        const [x, y] = P(R[ri], rad(deg));
        if (y > HEIGHT - 30 || Math.abs(x) > hw - 10)
            continue;
        ink.glow(x, y, 30 + ri * 3, c.hot, 0.4 * g, 40);
        ink.circle({ s: c.hot, w: 1, o: 0.9, z: 41 }, x, y, 7);
        ink.circle({ f: c.spark, z: 42 }, x, y, 2.4);
        // target brackets
        const b = 12, l = 4;
        for (const [sx2, sy2] of [[-1, -1], [1, -1], [1, 1], [-1, 1]])
            ink.poly({ s: c.hot, w: 1, o: 0.6, z: 41 }, [[x + sx2 * b, y + sy2 * (b - l)], [x + sx2 * b, y + sy2 * b], [x + sx2 * (b - l), y + sy2 * b]]);
    }

    vignette(ink, c, hw, 0, 380, 1900, 0.3, 0.9);
    quietZone(ink, c, hw);
}
