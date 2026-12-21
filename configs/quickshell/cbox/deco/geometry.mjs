// Pure geometry of the Lacquer look: the cut-corner outline, the stair variant,
// inward offsets, line bands, soft-shadow layers and the drawings. No Qt in
// here, so geometry.test.mjs checks it with bun and the QML side
// (deco/*.qml) only turns the numbers into Shape paths.
//
// A polygon is an array of [x, y] in item pixels, clockwise on screen (y down).
// A "ring" is what every line of the look is made of: the area between a
// polygon offset inward by d0 and the same polygon offset by d1. QtQuick.Shapes
// strokes cannot take a gradient, a fade or a pixel-exact stair, a filled ring
// can, so the shell draws no strokes at all: a line is a ring path filled with a
// colour or a LinearGradient (see Band.qml).

const EPS = 1e-9;
const SQRT2 = Math.SQRT2;

function same(a, b) {
    return Math.abs(a[0] - b[0]) < EPS && Math.abs(a[1] - b[1]) < EPS;
}

// ---- outline ---------------------------------------------------------------

// The outline of a w x h box whose corners are cut at 45 degrees, clockwise from
// the top-left corner:
//
//   cuts   { tl, tr, br, bl }: size of each cut in px (0 = square corner)
//   stair  draw each cut as `steps` stairs (the small-control corner) instead of
//          one diagonal; the inner corners of the stairs lie on the diagonal
//
// Returns { points, sides }; sides[i] names the edge from points[i] to
// points[(i + 1) % n]: "top", "right", "bottom", "left" or "cut".
export function outline(w, h, cuts, stair, steps) {
    const points = [];
    const sides = [];
    const n = steps > 0 ? steps : 2;

    function add(x, y, side) {
        const last = points.length - 1;
        if (last >= 0 && same(points[last], [x, y])) {
            sides[last] = side;
            return;
        }
        points.push([x, y]);
        sides.push(side);
    }

    // A corner at the position given by (sx, sy) in {0, 1}: the run of vertices
    // from where the cut starts on the incoming edge to where it ends on the
    // outgoing one; `out` names that outgoing edge.
    function corner(c, sx, sy, out) {
        if (!(c > 0)) {
            add(sx * w, sy * h, out);
            return;
        }
        // Local run for the top-left corner, from (0, c) to (c, 0).
        const run = [[0, c]];
        if (stair) {
            const s = c / n;
            let x = 0;
            let y = c;
            for (let i = 0; i < n; ++i) {
                x += s;
                run.push([x, y]);
                y -= s;
                run.push([x, y]);
            }
        } else {
            run.push([c, 0]);
        }
        // Mirror the run into place and into clockwise order.
        const placed = run.map(p => [sx === 0 ? p[0] : w - p[0], sy === 0 ? p[1] : h - p[1]]);
        // Top-left and bottom-right runs go from the incoming edge to the outgoing one as drawn;
        // top-right and bottom-left runs are mirrored once, so they come out reversed.
        const mirrored = (sx === 1) !== (sy === 1);
        const ordered = mirrored ? placed.reverse() : placed;
        for (let i = 0; i < ordered.length; ++i)
            add(ordered[i][0], ordered[i][1], i === ordered.length - 1 ? out : "cut");
    }

    corner(cuts.tl, 0, 0, "top");
    corner(cuts.tr, 1, 0, "right");
    corner(cuts.br, 1, 1, "bottom");
    corner(cuts.bl, 0, 1, "left");

    // The last vertex may coincide with the first (a cut that reaches the middle).
    if (points.length > 1 && same(points[0], points[points.length - 1])) {
        points.pop();
        sides.pop();
    }
    return { points, sides };
}

// ---- offsets ---------------------------------------------------------------

function area2(pts) {
    let a = 0;
    for (let i = 0; i < pts.length; ++i) {
        const p = pts[i];
        const q = pts[(i + 1) % pts.length];
        a += p[0] * q[1] - q[0] * p[1];
    }
    return a;
}

// +1 when the polygon is clockwise on screen, so that the inward normal of the
// edge (dx, dy) is (-dy * sign, dx * sign).
export function inwardSign(pts) {
    return area2(pts) > 0 ? 1 : -1;
}

function offsetLine(p, q, sign, d) {
    const dx = q[0] - p[0];
    const dy = q[1] - p[1];
    const len = Math.hypot(dx, dy);
    const ux = dx / len;
    const uy = dy / len;
    return { x: p[0] - uy * sign * d, y: p[1] + ux * sign * d, ux, uy };
}

function meet(a, b) {
    const det = -a.ux * b.uy + b.ux * a.uy;
    if (Math.abs(det) < EPS)
        return [b.x, b.y];
    const rx = b.x - a.x;
    const ry = b.y - a.y;
    const t = (rx * -b.uy + b.ux * ry) / det;
    return [a.x + t * a.ux, a.y + t * a.uy];
}

// The polygon moved inward by d px with mitred corners (d < 0 moves outward).
export function inset(pts, d) {
    if (d === 0)
        return pts.map(p => [p[0], p[1]]);
    const n = pts.length;
    const sign = inwardSign(pts);
    const lines = [];
    for (let i = 0; i < n; ++i)
        lines.push(offsetLine(pts[i], pts[(i + 1) % n], sign, d));
    const out = [];
    for (let i = 0; i < n; ++i)
        out.push(meet(lines[(i + n - 1) % n], lines[i]));
    return out;
}

// An open run of vertices moved inward by d, where `sign` is inwardSign() of the
// closed polygon it belongs to. The ends move along their only edge's normal,
// so the end faces of a band stay square to it.
export function insetOpen(run, sign, d) {
    const n = run.length;
    if (n < 2)
        return run.map(p => [p[0], p[1]]);
    const lines = [];
    for (let i = 0; i < n - 1; ++i)
        lines.push(offsetLine(run[i], run[i + 1], sign, d));
    const out = [[lines[0].x, lines[0].y]];
    for (let i = 1; i < n - 1; ++i)
        out.push(meet(lines[i - 1], lines[i]));
    const l = lines[n - 2];
    const len = Math.hypot(run[n - 1][0] - run[n - 2][0], run[n - 1][1] - run[n - 2][1]);
    out.push([l.x + l.ux * len, l.y + l.uy * len]);
    return out;
}

// ---- bands -----------------------------------------------------------------

// Closed polygons whose filled area is the ring between inset d0 and inset d1
// of `pts`. The hole is wound the other way, so both the non-zero and the
// even-odd fill rule leave it empty.
export function ring(pts, d0, d1) {
    return [inset(pts, d0), inset(pts, d1).reverse()];
}

// The same band along the edges of an outline that are not skipped: `skip`
// lists side names ("top", ...). With nothing skipped it is the closed ring;
// otherwise one closed polygon per run of kept edges, whose end faces are square
// to the first and last edge of the run.
export function band(shape, d0, d1, skip) {
    const pts = shape.points;
    const sides = shape.sides;
    const n = pts.length;
    const skipped = s => skip.indexOf(s) >= 0;
    if (!sides.some(skipped))
        return ring(pts, d0, d1);

    let start = -1;
    for (let i = 0; i < n; ++i) {
        if (!skipped(sides[i]) && skipped(sides[(i + n - 1) % n])) {
            start = i;
            break;
        }
    }
    const polygons = [];
    if (start < 0)
        return polygons;

    const sign = inwardSign(pts);
    let run = null;
    for (let k = 0; k < n; ++k) {
        const i = (start + k) % n;
        if (skipped(sides[i])) {
            run = null;
            continue;
        }
        if (run === null) {
            run = [pts[i]];
            polygons.push(run);
        }
        run.push(pts[(i + 1) % n]);
    }
    return polygons.map(r => insetOpen(r, sign, d0).concat(insetOpen(r, sign, d1).reverse()));
}

// ---- attached edges --------------------------------------------------------

// The words of a space-separated string such as "top right". The four edge names
// ("top", "right", "bottom", "left") make a box square at their corners and skip
// their lines; any other word names a side of an explicit polygon (see barOutline)
// whose line is skipped.
export function edges(attached) {
    return String(attached || "").split(/\s+/).filter(e => e.length > 0);
}

// ---- the bar ---------------------------------------------------------------

// The outline of the bar's glass as ONE polygon, clockwise, with the crown and any
// drop-downs hanging from it, so that the compositor blurs one shape and no seam
// shows where they join. `width` and `height` are the bar's; `crown` is
// Theme.crown; `cut` the sheets' corner cut. `attach` lists what hangs from the
// bar, in any order:
//   { kind: "crown" }                          the clock's two steps, centred
//   { kind: "shaft", bottom: y }               the crown grown into the calendar, down to y
//   { kind: "drop", x0, x1, bottom: y }        a drop-down from x0 to x1, down to y
// Returns { points, sides }; the sides are named so that CutShape's `attached`
// can leave any of them out of a line: "top" and "left" and "right" (the screen
// edges), "bar" (the flat lower edge), "crown" (the clock's steps) and, for the
// calendar and drop-downs, "drop" (their sides and bottoms, cut corners included).
export function barOutline(width, height, crown, cut, attach) {
    const cx = width / 2;
    const y0 = height;
    const y1 = height + crown.step;
    const y2 = height + crown.depth;
    const list = attach.slice().sort((a, b) => {
        const ax = a.kind === "drop" ? a.x0 : cx;
        const bx = b.kind === "drop" ? b.x0 : cx;
        return ax - bx;
    });

    // The lower contour, left to right: [x, y, side of the segment that follows].
    const contour = [[0, y0, "bar"]];
    list.forEach(a => {
        if (a.kind === "crown") {
            contour.push([cx - crown.outerHalf, y0, "crown"], [cx - crown.outerHalf, y1, "crown"], [cx - crown.innerHalf, y1, "crown"], [cx - crown.innerHalf, y2, "crown"],
                [cx + crown.innerHalf, y2, "crown"], [cx + crown.innerHalf, y1, "crown"], [cx + crown.outerHalf, y1, "crown"], [cx + crown.outerHalf, y0, "bar"]);
        } else if (a.kind === "shaft") {
            const b = a.bottom;
            contour.push([cx - crown.outerHalf, y0, "crown"], [cx - crown.outerHalf, y1, "crown"], [cx - crown.innerHalf, y1, "drop"], [cx - crown.innerHalf, b - cut, "drop"],
                [cx - crown.innerHalf + cut, b, "drop"], [cx + crown.innerHalf - cut, b, "drop"], [cx + crown.innerHalf, b - cut, "drop"], [cx + crown.innerHalf, y1, "crown"],
                [cx + crown.outerHalf, y1, "crown"], [cx + crown.outerHalf, y0, "bar"]);
        } else {
            const b = a.bottom;
            contour.push([a.x0, y0, "drop"], [a.x0, b - cut, "drop"], [a.x0 + cut, b, "drop"], [a.x1 - cut, b, "drop"], [a.x1, b - cut, "drop"], [a.x1, y0, "bar"]);
        }
    });
    contour.push([width, y0, "right"]);

    // Clockwise: the top edge, the right edge, then the contour from right to left.
    const points = [[0, 0], [width, 0]];
    const sides = ["top", "right"];
    for (let i = contour.length - 1; i >= 0; --i) {
        points.push([contour[i][0], contour[i][1]]);
        // The segment from contour[i] to contour[i - 1] is the one that followed
        // contour[i - 1] when read left to right.
        sides.push(i > 0 ? contour[i - 1][2] : "left");
    }
    // The last point is (0, height); its segment closes on (0, 0): the left edge.
    return { points, sides };
}

// ---- soft shadow -----------------------------------------------------------

// Standard normal CDF (Abramowitz-Stegun 7.1.26 on erf).
export function normalCdf(x) {
    const t = 1 / (1 + 0.3275911 * Math.abs(x) / SQRT2);
    const y = 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * Math.exp(-x * x / 2);
    return x >= 0 ? 0.5 * (1 + y) : 0.5 * (1 - y);
}

// Clips a convex polygon to the half-plane a*x + b*y >= c (Sutherland-Hodgman).
function clipHalf(poly, a, b, c) {
    const out = [];
    const n = poly.length;
    for (let i = 0; i < n; ++i) {
        const p = poly[i];
        const q = poly[(i + 1) % n];
        const dp = a * p[0] + b * p[1] - c;
        const dq = a * q[0] + b * q[1] - c;
        if (dp >= 0)
            out.push(p);
        if ((dp >= 0) !== (dq >= 0)) {
            const t = dp / (dp - dq);
            out.push([p[0] + t * (q[0] - p[0]), p[1] + t * (q[1] - p[1])]);
        }
    }
    return out;
}

// How far a shadow reaches beyond each side of a w x h box, px.
export function shadowReach(blur, dx, dy) {
    const r = Math.ceil(2.3 * blur);
    return {
        left: Math.max(0, r - dx),
        right: Math.max(0, r + dx),
        top: Math.max(0, r - dy),
        bottom: Math.max(0, r + dy)
    };
}

// The layers of a soft shadow: what a gaussian-blurred copy of the box, moved by
// (dx, dy) and drawn at `opacity`, looks like outside the box. Each layer is a
// ring (outer polygon, the box as the hole) with a small alpha; stacked, the
// alphas add up to the gaussian falloff. Nothing is drawn inside the box.
//
//   cuts      { tl, tr, br, bl } of the box
//   blur      gaussian sigma in px (the CSS blur radius)
//   opacity   alpha of the shadow colour where the blurred copy is solid
//   count     number of layers
//   margin    the polygons are returned relative to a box moved by (ox, oy), the
//             room the caller keeps around the box
//
// Returns [{ polygons, alpha }], outermost layer first, and `peak`, the highest
// total alpha anywhere outside the box (next to the box on the side the shadow
// falls to).
export function shadowLayers(w, h, cuts, blur, dx, dy, opacity, count, ox, oy) {
    const hole = outline(w, h, cuts, false, 0).points.map(p => [p[0] + ox, p[1] + oy]);
    const rMin = -Math.max(Math.abs(dx), Math.abs(dy));
    const rMax = Math.ceil(2.3 * blur);
    const step = (rMax - rMin) / count;
    const target = r => opacity * (1 - normalCdf(r / blur));
    const layers = [];
    let before = 0;
    for (let k = 0; k < count; ++k) {
        const r = rMax - k * step;
        const mid = r - step / 2;
        const total = target(mid);
        const a = 1 - (1 - total) / (1 - before);
        before = total;

        const left = Math.min(0, dx - r);
        const right = Math.max(w, w + dx + r);
        const top = Math.min(0, dy - r);
        const bottom = Math.max(h, h + dy + r);
        let poly = [[left, top], [right, top], [right, bottom], [left, bottom]];
        const d = r * SQRT2;
        // The half-planes of the four diagonals, moved like the box and grown by r;
        // never tighter than the box's own cut, so the layer always contains the box.
        if (cuts.tl > 0)
            poly = clipHalf(poly, 1, 1, Math.min(cuts.tl, cuts.tl + dx + dy - d));
        if (cuts.tr > 0)
            poly = clipHalf(poly, -1, 1, Math.min(cuts.tr, cuts.tr - dx + dy - d) - w);
        if (cuts.br > 0)
            poly = clipHalf(poly, -1, -1, Math.min(cuts.br, cuts.br - dx - dy - d) - w - h);
        if (cuts.bl > 0)
            poly = clipHalf(poly, 1, -1, Math.min(cuts.bl, cuts.bl + dx - dy - d) - h);
        poly = poly.map(p => [p[0] + ox, p[1] + oy]);
        layers.push({ polygons: [poly, hole.slice().reverse()], alpha: a });
    }
    return { layers, peak: target(rMin) };
}

// The shadow of an arbitrary polygon: the same layers as shadowLayers(), but
// each is the polygon grown by r with mitred corners and there is no offset
// (growing and moving at once would let a layer miss part of the polygon).
// `ox`, `oy` is where the polygon's origin sits in the returned coordinates.
export function outlineShadow(points, blur, opacity, count, ox, oy) {
    const hole = points.map(p => [p[0] + ox, p[1] + oy]);
    const rMax = Math.ceil(2.3 * blur);
    const step = rMax / count;
    const target = r => opacity * (1 - normalCdf(r / blur));
    const layers = [];
    let before = 0;
    for (let k = 0; k < count; ++k) {
        const r = rMax - k * step;
        const total = target(r - step / 2);
        const a = 1 - (1 - total) / (1 - before);
        before = total;
        layers.push({ polygons: [inset(hole, -r), hole.slice().reverse()], alpha: a });
    }
    return { layers, peak: target(0) };
}

// ---- drawings --------------------------------------------------------------

// A diamond with half-diagonal r centred on (cx, cy).
export function diamond(cx, cy, r) {
    return [[cx, cy - r], [cx + r, cy], [cx, cy + r], [cx - r, cy]];
}

// One chevron ">" (direction "right") or "<" as a closed band polygon of width
// `line`, `height` tall, its tip `depth` from its back.
export function chevron(x, y, depth, height, line, direction) {
    const mid = y + height / 2;
    const run = direction === "right"
        ? [[x, y], [x + depth, mid], [x, y + height]]
        : [[x + depth, y], [x, mid], [x + depth, y + height]];
    // Offset both sides of the centre line by half the width.
    const a = insetOpen(run, 1, -line / 2);
    const b = insetOpen(run, 1, line / 2).reverse();
    return a.concat(b);
}

// The frieze of the inlay: `count` chevrons, `step` apart, as band polygons.
export function frieze(count, step, height, line, direction) {
    const out = [];
    for (let i = 0; i < count; ++i)
        out.push(chevron(1 + i * step, 0, height / 2, height, line, direction));
    return out;
}

// A ray as a thin quad: the segment from radius r0 to r1 at `angle` degrees,
// measured as in the mockup (x = cx + r cos a, y = cy - r sin a), so 270 is
// straight down on screen.
export function ray(cx, cy, r0, r1, angle, width) {
    const t = angle * Math.PI / 180;
    const ux = Math.cos(t);
    const uy = -Math.sin(t);
    const nx = -uy * width / 2;
    const ny = ux * width / 2;
    return [
        [cx + r0 * ux + nx, cy + r0 * uy + ny],
        [cx + r1 * ux + nx, cy + r1 * uy + ny],
        [cx + r1 * ux - nx, cy + r1 * uy - ny],
        [cx + r0 * ux - nx, cy + r0 * uy - ny]
    ];
}

// The rays of the sunburst: alternating long and short, every `step` degrees from
// 186 to 354 (the horizon itself stays clear).
export function rays(cx, cy, inner, long, short, step, width) {
    const out = [];
    for (let a = 186; a <= 354; a += step) {
        const even = Math.floor(a / step) % 2 === 0;
        out.push(ray(cx, cy, inner, even ? long : short, a, width));
    }
    return out;
}

// The stepped skyline drawing: the silhouette, the spire, the vertical flutes.
//   scale  1 = 472 px wide, 520 px tall (base on y = 0, apex at -520 * scale)
// Everything is returned in item coordinates for an item `width` x `height`
// whose bottom centre is the base.
const SKYLINE_BLOCKS = [
    [-76, 76, 250], [-56, 56, 330], [-34, 34, 392], [-17, 17, 436],
    [-168, -104, 168], [-150, -112, 214], [-134, -124, 252],
    [104, 168, 168], [112, 150, 214], [124, 134, 252],
    [-236, -168, 112], [-222, -180, 140], [168, 236, 112], [180, 222, 140],
    [-76, -34, 190], [34, 76, 190]
];

export function skyline(scale) {
    const xs = [];
    SKYLINE_BLOCKS.forEach(b => {
        if (xs.indexOf(b[0]) < 0) xs.push(b[0]);
        if (xs.indexOf(b[1]) < 0) xs.push(b[1]);
    });
    xs.sort((a, b) => a - b);

    const profile = [];
    for (let i = 0; i < xs.length - 1; ++i) {
        const xm = (xs[i] + xs[i + 1]) / 2;
        let top = 0;
        SKYLINE_BLOCKS.forEach(b => {
            if (b[0] <= xm && xm <= b[1] && b[2] > top)
                top = b[2];
        });
        profile.push([xs[i], xs[i + 1], top]);
    }

    const half = 236 * scale;
    const base = 520 * scale;
    const px = x => half + x * scale;
    const py = y => base - y * scale;

    // The silhouette, clockwise on screen: up the left side, over the top, down.
    const sil = [[px(xs[0]), py(0)]];
    profile.forEach(p => {
        sil.push([px(p[0]), py(p[2])]);
        sil.push([px(p[1]), py(p[2])]);
    });
    sil.push([px(xs[xs.length - 1]), py(0)]);
    // Drop repeated points (neighbouring segments at the same height) and the
    // points in the middle of a straight run.
    const pts = [];
    sil.forEach(p => {
        if (pts.length === 0 || !same(pts[pts.length - 1], p))
            pts.push(p);
    });
    const clean = pts.filter((p, i) => {
        const a = pts[(i + pts.length - 1) % pts.length];
        const b = pts[(i + 1) % pts.length];
        return Math.abs((p[0] - a[0]) * (b[1] - p[1]) - (p[1] - a[1]) * (b[0] - p[0])) > 1e-6;
    });

    const spire = [[px(-6), py(436)], [px(0), py(520)], [px(6), py(436)]];

    const flutes = [];
    profile.forEach(p => {
        if (p[2] < 120)
            return;
        const k = Math.floor((p[1] - p[0]) / 9);
        for (let j = 1; j < k; ++j) {
            const fx = px(p[0] + j * (p[1] - p[0]) / k);
            flutes.push([fx, py(p[2]) + 10, fx, py(0)]);
        }
    });
    return { silhouette: clean, spire, flutes, width: 2 * half, height: base };
}

// A thin quad for the straight segment a-b, `width` px wide.
export function segment(x0, y0, x1, y1, width) {
    const dx = x1 - x0;
    const dy = y1 - y0;
    const len = Math.hypot(dx, dy);
    const nx = -dy / len * width / 2;
    const ny = dx / len * width / 2;
    return [[x0 + nx, y0 + ny], [x1 + nx, y1 + ny], [x1 - nx, y1 - ny], [x0 - nx, y0 - ny]];
}

// The drawn memory-module icon (20 x 16, line 1.4): the housing as a ring, three
// chips and five pins as filled rectangles.
export function memoryIcon() {
    const housing = [[1.2, 2.8], [18.8, 2.8], [18.8, 10.8], [11.4, 10.8], [11.4, 9.2], [8.6, 9.2], [8.6, 10.8], [1.2, 10.8]];
    const lw = 1.4;
    const polygons = [inset(housing, -lw / 2), inset(housing, lw / 2).reverse()];
    [3.4, 8.3, 13.2].forEach(x => polygons.push([[x, 5], [x + 3.4, 5], [x + 3.4, 8.4], [x, 8.4]]));
    [3.6, 6.2, 12.2, 14.8, 17.4].forEach(x => polygons.push([[x - lw / 2, 12.4], [x + lw / 2, 12.4], [x + lw / 2, 14.4], [x - lw / 2, 14.4]]));
    return { polygons, width: 20, height: 16 };
}

// The drawn pill (16 x 16, line 1.4), the keep-awake mark as Amphetamine draws it: a
// capsule rising at 45 degrees, split across its middle. Empty, it is the outline as a
// ring and the split as a bar; full, it is its two halves, solid, with the split left
// open between them. Both have the same silhouette.
export function pillIcon(full) {
    const lw = 1.4;
    // The radius of the round ends (to the middle of the line), how far their centres
    // are from the middle, and segments per half circle.
    const r = 3.6;
    const reach = 5;
    const steps = 12;
    const c = Math.SQRT1_2;
    // (s, t): s along the capsule, rising to the right; t across it. The map keeps
    // the winding, so every polygon below winds the same way.
    const at = (s, t) => [8 + (s + t) * c, 8 + (t - s) * c];
    // The round end at side * reach, of radius `radius`, closed by a flat side at side * cut.
    const end = (side, radius, cut) => {
        const pts = [at(side * cut, -side * radius)];
        for (let i = 0; i <= steps; ++i) {
            const a = -Math.PI / 2 + Math.PI * i / steps;
            pts.push(at(side * (reach + radius * Math.cos(a)), side * radius * Math.sin(a)));
        }
        pts.push(at(side * cut, side * radius));
        return pts;
    };
    const outer = r + lw / 2;
    if (full)
        return { polygons: [end(1, outer, lw / 2), end(-1, outer, lw / 2)], width: 16, height: 16 };
    const capsule = radius => end(1, radius, 0).slice(1, -1).concat(end(-1, radius, 0).slice(1, -1));
    const split = [at(-lw / 2, -r), at(lw / 2, -r), at(lw / 2, r), at(-lw / 2, r)];
    return { polygons: [capsule(outer), capsule(r - lw / 2).reverse(), split], width: 16, height: 16 };
}

// A half disc of radius r above the horizon (y <= cy), flat side down, as a polygon.
export function halfDisc(cx, cy, r, segments) {
    const out = [];
    for (let i = 0; i <= segments; ++i) {
        const t = Math.PI * (1 - i / segments);
        out.push([cx + r * Math.cos(t), cy - r * Math.sin(t)]);
    }
    return out;
}

// The upper half of a ring between radii r0 and r1, as one polygon.
export function halfRing(cx, cy, r0, r1, segments) {
    const outer = halfDisc(cx, cy, r1, segments);
    const inner = halfDisc(cx, cy, r0, segments).reverse();
    return outer.concat(inner);
}

// Polygons scaled about the origin.
export function scaled(polygons, k) {
    return polygons.map(poly => poly.map(p => [p[0] * k, p[1] * k]));
}
