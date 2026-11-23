// circuit: bands of data traces run in from the screen edges and stop at the setbacks of a stepped
// tower on the axis; the tower's contours terrace its body, and a three-lane bus runs down the seam.
import { CROWN, HEIGHT, hash, mirror, quietZone, vignette } from "./ink.mjs";

const PITCH = 6;
// Tower tiers: [top y, half width]. Each tier is wider than the one above; the crown is the first.
const TIERS = [[0, 250], [210, 360], [400, 490], [610, 640], [850, 810], [1110, 1000], [1380, 1220]];

function half(y) {
    let w = TIERS[0][1];
    for (const t of TIERS)
        if (y >= t[0])
            w = t[1];
    return w;
}

// The setback outline of the tower eroded by d on every side, right half, as a polyline from the top
// to the bottom edge. Where the tower is narrower than d the line runs along the axis (x = 0).
function contour(d, yTop) {
    const pts = [[Math.max(half(yTop) - d, 0), yTop + d]];
    for (let i = 1; i < TIERS.length; ++i) {
        const [t, w] = TIERS[i];
        const pw = TIERS[i - 1][1];
        pts.push([Math.max(pw - d, 0), t + d]);
        pts.push([Math.max(w - d, 0), t + d]);
    }
    pts.push([Math.max(TIERS[TIERS.length - 1][1] - d, 0), HEIGHT + 10]);
    return pts;
}

export function circuit(ink, c, hw) {
    const g = c.gain;
    const O = o => Math.min(1, o * g);
    const fadeX = ink.paint("radial", [0, 420, 2300], [[0, c.dim, 1], [0.5, c.dim, 0.85], [1, c.dim, 0.35]]);

    ink.glow(0, CROWN, 760, c.hot, 0.09 * g, 95);

    // ---- bands
    const lanes = [];
    let y = CROWN + 20;
    let b = 0;
    while (y < HEIGHT) {
        const n = [1, 2, 3, 3, 4, 5, 6][Math.floor(hash(b, 1, 1) * 7)];
        const gap = 12 + Math.floor(hash(b, 2, 1) * 5) * 8;
        const jog = gap >= 28 && hash(b, 6, 1) > 0.45 ? (hash(b, 7, 1) > 0.5 ? 12 : 18) : 0;
        const hmax = Math.max(half(y), half(y + (n - 1) * PITCH + Math.abs(jog) + 8));
        const jxOf = side => hmax + 80 + Math.floor(hash(b, 8, side + 3) * 600);
        for (const side of [1, -1]) {
            for (let k = 0; k < n; ++k) {
                const yy = Math.round(y + k * PITCH) + 0.5;
                let near = false;
                for (const t of TIERS)
                    if (Math.abs(yy - t[0]) < 8 || (jog && Math.abs(yy + jog - t[0]) < 8))
                        near = true;
                if (near)
                    continue;
                const sd = hash(b, k, side + 5);
                const x0 = half(yy) + 7;
                const x1 = hw + 20;
                // the step of a jogging bundle: somewhere along the run, the same for every lane of the bundle
                const jx = jxOf(side);
                const style = hash(b, k, side + 11);
                const o = (0.62 - 0.04 * k) * (style > 0.85 ? 0.7 : 1);
                const da = style > 0.9 ? "44 5" : style > 0.82 ? "2 5" : "";
                const st = { s: fadeX, w: 1, o: O(o), da, z: 20 };
                if (jog) {
                    ink.poly(st, [[side * x0, yy], [side * jx, yy], [side * (jx + Math.abs(jog)), yy + jog], [side * x1, yy + jog]], false);
                } else {
                    ink.line(st, side * x0, yy, side * x1, yy);
                }
                lanes.push([side, yy, x0, jog ? jx : 0]);
                // a pad at the end of one lane in three
                if (sd > 0.66)
                    ink.circle({ s: c.dim, w: 1, o: O(0.8), z: 22 }, side * (x0 - 3.5), yy, 2.2);
                else
                    ink.line({ s: c.dim, w: 1, o: O(0.7), z: 22 }, side * (x0 - 3.5), yy - 3, side * (x0 - 3.5), yy + 3);
                if (sd > 0.955) {
                    ink.glow(side * (x0 - 3.5), yy, 20, c.hot, 0.5 * g, 40);
                    ink.circle({ f: c.hot, z: 42 }, side * (x0 - 3.5), yy, 2.4);
                }
            }
        }
        // ties: short bars across the bundle at intervals
        if (n > 1) {
            for (const side of [1, -1]) {
                for (let j = 0; j < 6; ++j) {
                    const tx = hmax + 90 + j * (190 + Math.floor(hash(b, j, side + 21) * 120)) + Math.floor(hash(b, j, side + 33) * 40);
                    if (tx > hw - 20)
                        break;
                    if (jog && Math.abs(tx - jxOf(side)) < 40)
                        continue;
                    ink.line({ s: c.dim, w: 1, o: O(0.5), z: 23 }, side * tx, y - 2.5, side * tx, y + (n - 1) * PITCH + 3.5);
                }
            }
        }
        y += n * PITCH + gap;
        b++;
    }

    // ---- packets: short bright runs on lanes, thicker near the tower
    lanes.forEach(([side, yy, x0, jx], i) => {
        const r = hash(i, 5, 5);
        if (r > 0.16)
            return;
        const dist = 30 + Math.floor(hash(i, 6, 6) * 500) * (0.4 + hash(i, 7, 7));
        const len = 14 + Math.floor(hash(i, 8, 8) * 5) * 10;
        const a = x0 + dist;
        if (jx && a + len > jx - 4)
            return;
        ink.line({ s: c.hot, w: 1, o: O(0.85 - dist / 1400), z: 24 }, side * a, yy, side * (a + len), yy);
    });

    // ---- setback outline and its contours
    const outline = [[250, CROWN + 8]];
    for (let i = 1; i < TIERS.length; ++i)
        outline.push([TIERS[i - 1][1], TIERS[i][0]], [TIERS[i][1], TIERS[i][0]]);
    outline.push([TIERS[TIERS.length - 1][1], HEIGHT]);
    ink.poly({ s: c.dim, w: 2, o: O(0.75), z: 26 }, outline, false);
    ink.poly({ s: c.dim, w: 2, o: O(0.75), z: 26 }, mirror(outline), false);
    for (let i = 1; i < TIERS.length; ++i) {
        const y2 = TIERS[i][0];
        const a = TIERS[i - 1][1], bb = TIERS[i][1];
        const o = O(0.95 - i * 0.1);
        ink.line({ s: c.hot, w: 2, o, z: 27 }, a, y2, bb, y2);
        ink.line({ s: c.hot, w: 2, o, z: 27 }, -a, y2, -bb, y2);
        ink.line({ s: c.dim, w: 1, o: O(0.35), da: "1 6", z: 18 }, bb + 10, y2, hw, y2);
        ink.line({ s: c.dim, w: 1, o: O(0.35), da: "1 6", z: 18 }, -bb - 10, y2, -hw, y2);
    }
    const ds = [9, 22, 40, 64, 96, 136, 184, 240, 304, 376, 456];
    const cs = ds.map(d => contour(d, CROWN + 8));
    // terraces: every other band between two contours carries a faint tone
    for (let i = 0; i + 1 < ds.length; i += 2) {
        const band = cs[i].concat(cs[i + 1].slice().reverse());
        ink.poly({ f: c.dim, fo: 0.05 * g, z: -30 }, band, true);
        ink.poly({ f: c.dim, fo: 0.05 * g, z: -30 }, mirror(band), true);
    }
    ds.forEach((d, i) => {
        const o = O(Math.max(0.1, 0.5 - i * 0.045));
        const line = cs[i].filter(q => q[0] >= 8);
        ink.poly({ s: c.dim, w: 1, o, z: 25 }, line, false);
        ink.poly({ s: c.dim, w: 1, o, z: 25 }, mirror(line), false);
    });
    // a diamond on each outer ledge corner, like the ones on the bar's inlay
    for (let i = 1; i < TIERS.length; ++i) {
        const y2 = TIERS[i][0], x2 = TIERS[i][1];
        for (const side of [1, -1])
            ink.poly({ f: c.hot, fo: 0.9 - i * 0.08, z: 43 }, [[side * (x2 + 7), y2], [side * x2, y2 - 7], [side * (x2 - 7), y2], [side * x2, y2 + 7]], true);
    }

    // ---- trunk: five lanes in the seam
    const fadeY = ink.paint("linear", [0, 60, 0, 1440], [[0, c.dim, 1], [0.55, c.dim, 0.85], [1, c.dim, 0.5]]);
    for (let i = -1; i <= 1; ++i) {
        const x = i * 7 + 0.5;
        ink.line({ s: fadeY, w: 1, o: O(i === 0 ? 0.9 : 0.55), da: i === 0 ? "" : "58 5 2 5", z: 28 }, x, CROWN + 14, x, HEIGHT);
    }
    for (let yy = 150; yy < HEIGHT; yy += 96)
        ink.line({ s: c.dim, w: 1, o: O(0.45), z: 27 }, -11.5, yy + 0.5, 12.5, yy + 0.5);
    for (const yy of [210, 610, 1110]) {
        ink.glow(0.5, yy, 24, c.hot, 0.4 * g, 40);
        ink.circle({ s: c.hot, w: 1, o: 0.9, z: 41 }, 0.5, yy, 6);
        ink.circle({ f: c.spark, z: 42 }, 0.5, yy, 2.2);
    }

    vignette(ink, c, hw, 0, 700, 1900, 0.5, 0.8);
    quietZone(ink, c, hw);
}
