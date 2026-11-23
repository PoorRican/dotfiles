// skyline: setback towers under a sky of stacked chevrons that point at the clock.
import { CROWN, HEIGHT, hash, mix, quietZone, vignette } from "./ink.mjs";

const BASE = HEIGHT + 10;

// Towers on the right of the axis (the left repeats them, a little shifted in height):
// [centre x, tiers from the base up as [half width, top y], spire top y (0: none), row].
// Row 0 is the front, 1 the middle, 2 the far row.
const TOWERS = [
    [330, [[116, 780], [90, 640], [64, 540], [38, 470]], 380, 0],
    [560, [[104, 900], [104, 720], [74, 690], [40, 650]], 560, 0],
    [770, [[58, 920], [36, 720], [18, 540]], 400, 0],
    [970, [[136, 900], [104, 770], [70, 680], [36, 640]], 560, 0],
    [1210, [[108, 820], [108, 700], [76, 662], [40, 612]], 520, 0],
    [1450, [[118, 950], [86, 850], [50, 780]], 700, 0],
    [1690, [[74, 1000], [44, 880], [22, 780]], 660, 0],
    [160, [[64, 700], [44, 600], [24, 520]], 440, 1],
    [450, [[58, 860], [58, 760], [34, 720]], 650, 1],
    [660, [[70, 800], [46, 700]], 590, 1],
    [870, [[52, 860], [30, 700]], 600, 1],
    [1090, [[62, 920], [40, 800], [20, 740]], 660, 1],
    [1330, [[66, 900], [42, 800]], 750, 1],
    [1570, [[60, 1010], [36, 900], [18, 820]], 740, 1],
    [250, [[40, 900], [22, 760]], 680, 2],
    [520, [[46, 980], [28, 850]], 780, 2],
    [1000, [[48, 990], [26, 880]], 800, 2],
    [1220, [[40, 1000], [20, 900]], 830, 2],
    [1520, [[44, 1030], [24, 940]], 860, 2],
];

// The tower on the axis: wider, taller, five tiers.
const AXIS = [[196, 1000], [152, 810], [112, 630], [76, 500], [44, 410]];
const AXIS_SPIRE = 296;

export function skyline(ink, c, hw) {
    const g = c.gain;
    const O = o => Math.min(1, o * g);
    const fade = ink.paint("radial", [0, CROWN, 2100], [[0, c.dim, 1], [0.35, c.dim, 0.75], [0.7, c.dim, 0.4], [1, c.dim, 0.12]]);
    const rowFill = [c.ink, mix(c.ink, c.wall, 0.5), c.wall];
    const rowLine = [0.7, 0.42, 0.22];

    ink.glow(0, CROWN, 760, c.hot, 0.1 * g, 95);

    // ---- sky: chevrons, apex on the axis
    const slope = Math.tan(24 * Math.PI / 180);
    for (let k = 0, y = CROWN + 18; y < 900; ++k, y += 24) {
        const heavy = k % 5 === 0;
        const dy = hw * slope;
        ink.poly({ s: fade, w: heavy ? 1.5 : 1, o: O(heavy ? 0.6 : 0.34), z: 10 }, [[-hw, y + dy], [0, y], [hw, y + dy]], false);
    }

    // One tower: outline, fill, ledges, fluting, windows.
    function tower(cx, tiers, spire, row, seed) {
        const n = tiers.length;
        const z = 20 + (2 - row) * 15;
        const lo = O(rowLine[row]);
        const cut = t => Math.max(2, Math.min(10, tiers[t][0] - (t + 1 < n ? tiers[t + 1][0] : 4)));
        const left = [[cx - tiers[0][0], BASE]];
        for (let t = 0; t < n; ++t) {
            const [w, y] = tiers[t];
            const k = cut(t);
            left.push([cx - w, y + k], [cx - w + k, y]);
            if (t + 1 < n)
                left.push([cx - tiers[t + 1][0], y]);
        }
        const topW = tiers[n - 1][0];
        const sp = Math.max(2.5, topW * 0.14);
        const topY = tiers[n - 1][1];
        const pts = left.slice();
        pts.push([cx - sp, topY]);
        if (spire > 0)
            pts.push([cx - sp * 0.4, spire + 36], [cx, spire], [cx + sp * 0.4, spire + 36]);
        pts.push([cx + sp, topY]);
        for (let i = left.length - 1; i >= 0; --i)
            pts.push([2 * cx - left[i][0], left[i][1]]);
        ink.poly({ f: rowFill[row], z }, pts, true);
        ink.poly({ s: c.dim, w: 1, o: lo, z: z + 1 }, pts, false);
        for (let t = 0; t + 1 < n; ++t) {
            const y = tiers[t][1];
            ink.line({ s: c.dim, w: 2, o: O(rowLine[row] * 0.6), z: z + 1 }, cx - tiers[t][0] + cut(t), y + 1, cx - tiers[t + 1][0], y + 1);
            ink.line({ s: c.dim, w: 2, o: O(rowLine[row] * 0.6), z: z + 1 }, cx + tiers[t + 1][0], y + 1, cx + tiers[t][0] - cut(t), y + 1);
        }
        if (row === 2)
            return;
        // fluting and window columns
        for (let t = 0; t < n; ++t) {
            const yTop = tiers[t][1] + 12;
            const yBot = (t === 0 ? BASE : tiers[t - 1][1]) - 8;
            const pitch = 8 + ((seed + t) % 2) * 2;
            const m = Math.floor((tiers[t][0] - 7) / pitch);
            for (let j = -m; j <= m; ++j) {
                const x = cx + j * pitch + 0.5;
                if (j % 2 === 0)
                    ink.line({ s: c.dim, w: 1, o: O(row === 0 ? 0.2 : 0.12), z: z + 2 }, x, yTop, x, yBot);
                else if (row === 0)
                    ink.line({ s: c.dim, w: 1, o: O(0.5), da: "2 10", z: z + 2 }, x, yTop + ((j * 3 % 10) + 10) % 10, x, yBot);
            }
            // a few lit windows
            if (row === 0) {
                for (let q = 0; q < 3; ++q) {
                    if (hash(seed, t, q) < 0.5)
                        continue;
                    const j = Math.floor((hash(seed, t, q + 9) * 2 - 1) * m);
                    const wy = yTop + 20 + Math.floor(hash(seed, t, q + 17) * Math.max(8, yBot - yTop - 40) / 12) * 12;
                    if (j % 2 === 0)
                        ink.rect({ f: c.hot, fo: 0.8, z: z + 3 }, cx + j * pitch - 0.5, wy, 3, 5);
                }
            }
        }
        if (spire > 0)
            ink.line({ s: c.dim, w: 1, o: O(0.6), z: z + 2 }, cx + 0.5, spire - 46, cx + 0.5, spire + 36);
    }

    const beacons = [];
    for (const row of [2, 1, 0]) {
        TOWERS.forEach(([x, tiers, spire, r], i) => {
            if (r !== row)
                return;
            for (const side of [1, -1]) {
                const dy = side === -1 ? ((hash(i, 3, 3) * 50) | 0) - 20 : 0;
                const ts = tiers.map(t => [t[0], t[1] + dy]);
                const cx = side * x;
                if (Math.abs(cx) - tiers[0][0] > hw)
                    continue;
                tower(cx, ts, spire > 0 ? spire + dy : 0, r, 100 + i * 7 + (side === -1 ? 3 : 0));
                if (r === 0 && spire > 0)
                    beacons.push([cx, spire + dy]);
            }
        });
        if (row === 0) {
            tower(0, AXIS, AXIS_SPIRE, 0, 5);
            beacons.push([0, AXIS_SPIRE]);
        }
        if (row === 1) {
            // low haze between the rows: the city's own light
            ink.field(40, "linear", [0, 700, 0, HEIGHT], [[0, c.hot, 0], [1, c.hot, 0.07 * g]], -hw, 700, 2 * hw, HEIGHT - 700);
        }
    }
    ink.field(75, "linear", [0, 900, 0, HEIGHT], [[0, c.hot, 0], [1, c.hot, 0.07 * g]], -hw, 900, 2 * hw, HEIGHT - 900);
    // the foot of the city is calm: the bottom strip is seen between windows
    ink.field(76, "linear", [0, HEIGHT - 150, 0, HEIGHT], [[0, c.wall, 0], [1, c.wall, 0.6]], -hw, HEIGHT - 150, 2 * hw, 150);

    // the tether from the crown to the axis spire, and beacons on the highest spires
    ink.line({ s: c.hot, w: 1, o: 0.5, da: "6 5", z: 70 }, 0.5, CROWN + 16, 0.5, AXIS_SPIRE - 12);
    for (const [x, y] of beacons) {
        if (y < 650 && Math.abs(x) < hw - 10) {
            ink.glow(x, y, 28, c.hot, 0.45 * g, 72);
            ink.circle({ f: c.hot, z: 73 }, x, y, 2.6);
        }
    }

    vignette(ink, c, hw, 0, 600, 2000, 0.55, 0.75);
    quietZone(ink, c, hw);
}
