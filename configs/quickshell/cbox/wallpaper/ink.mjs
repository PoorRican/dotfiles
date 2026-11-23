// Drawing kit for the wallpaper designs: colour mixing, a path batcher, gradients.
// Pure functions and one class; no QML, no Quickshell.

export const HEIGHT = 1440;      // design height in units
export const CROWN = 60;         // y of the half-sun that closes the clock crown, in units

// ---- colour -----------------------------------------------------------------------------------

// Colours reach the SVG as #rrggbb only: anything else (a missing palette key, a stray format) is an
// error here rather than text Qt's parser has to reject.
function rgb(hex) {
    const h = String(hex);
    if (!/^#[0-9a-fA-F]{6}$/.test(h))
        throw new Error("wallpaper: colour must be #rrggbb, got " + h);
    return [parseInt(h.slice(1, 3), 16), parseInt(h.slice(3, 5), 16), parseInt(h.slice(5, 7), 16)];
}

function toHex(c) {
    return "#" + c.map(v => Math.max(0, Math.min(255, Math.round(v))).toString(16).padStart(2, "0")).join("");
}

// `t` of b into a.
export function mix(a, b, t) {
    const x = rgb(a), y = rgb(b);
    return toHex([x[0] + (y[0] - x[0]) * t, x[1] + (y[1] - x[1]) * t, x[2] + (y[2] - x[2]) * t]);
}

export function luminance(hex) {
    const c = rgb(hex).map(v => {
        v /= 255;
        return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
    });
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2];
}

// ---- numbers ----------------------------------------------------------------------------------

// Every number that reaches the SVG text is written here: finite, at most `decimals` places, trailing
// zeros trimmed, never exponent notation (toFixed uses it only from 1e21), never "-0". A value that
// cannot be written that way is a bug in a design, and throws instead of becoming "NaN" in path data,
// which Qt's parser answers by truncating the path.
export function fixed(v, decimals) {
    if (typeof v !== "number" || !Number.isFinite(v) || Math.abs(v) >= 1e15)
        throw new Error("wallpaper: cannot write " + v + " as a number");
    const s = v.toFixed(decimals);
    const t = s.indexOf(".") < 0 ? s : s.replace(/0+$/, "").replace(/\.$/, "");
    return t === "-0" ? "0" : t;
}

// Opacity or other fraction: three decimals, clamped to 0..1.
export function op(v) {
    return fixed(Math.round(Math.max(0, Math.min(1, v)) * 1000) / 1000, 3);
}

// A coordinate or length in design units: one decimal.
export function n1(v) {
    return fixed(Math.round(v * 10) / 10, 1);
}

// What a stroke or fill may be: a #rrggbb colour or a gradient this class made. A dash pattern is plain
// non-negative decimals.
const PAINT = /^(#[0-9a-fA-F]{6}|url\(#g\d+\))$/;
const DASHES = /^\d+(\.\d+)?( \d+(\.\d+)?)*$/;

// A deterministic hash in [0, 1) of up to three integers.
export function hash(a, b, c) {
    let h = (a | 0) * 374761393 + (b | 0) * 668265263 + (c | 0) * 2147483647;
    h = (h ^ (h >>> 13)) * 1274126177;
    h = h ^ (h >>> 16);
    return (h >>> 0) / 4294967296;
}

// ---- the drawing ------------------------------------------------------------------------------

// Collects path data per style, so thousands of strokes come out as a few dozen <path>s: that is
// what keeps the SVG small to parse and cheap for Qt to rasterise once.
export class Ink {
    constructor() {
        this.batches = new Map();
        this.defs = [];
        this.parts = [];              // [z, text]
        this.gradients = 0;
    }

    // style: { s: stroke colour, w: width, o: opacity, f: fill colour, fo: fill opacity, da: dash, z }
    batch(st) {
        if ((st.s && !PAINT.test(st.s)) || (st.f && !PAINT.test(st.f)) || (st.da && !DASHES.test(st.da)))
            throw new Error("wallpaper: bad style " + JSON.stringify(st));
        const key = [st.z || 0, st.s || "", st.w || 1, st.o === undefined ? 1 : st.o, st.f || "", st.fo === undefined ? 1 : st.fo, st.da || "", st.cap || ""].join("|");
        let b = this.batches.get(key);
        if (!b) {
            b = { st, d: [] };
            this.batches.set(key, b);
        }
        return b.d;
    }

    line(st, x1, y1, x2, y2) {
        this.batch(st).push("M" + n1(x1) + " " + n1(y1) + "L" + n1(x2) + " " + n1(y2));
    }

    poly(st, pts, close) {
        if (pts.length < 2)
            return;
        let d = "M" + n1(pts[0][0]) + " " + n1(pts[0][1]);
        for (let i = 1; i < pts.length; ++i)
            d += "L" + n1(pts[i][0]) + " " + n1(pts[i][1]);
        this.batch(st).push(close ? d + "Z" : d);
    }

    circle(st, cx, cy, r) {
        this.batch(st).push("M" + n1(cx - r) + " " + n1(cy) + "a" + n1(r) + " " + n1(r) + " 0 1 0 " + n1(2 * r) + " 0a" + n1(r) + " " + n1(r) + " 0 1 0 " + n1(-2 * r) + " 0Z");
    }

    // A filled axis-aligned rectangle.
    rect(st, x, y, w, h) {
        this.batch(st).push("M" + n1(x) + " " + n1(y) + "h" + n1(w) + "v" + n1(h) + "h" + n1(-w) + "Z");
    }

    // A circular arc from angle a0 to a1 (radians, y down), radius r around (cx, cy).
    arc(st, cx, cy, r, a0, a1) {
        const x0 = cx + r * Math.cos(a0), y0 = cy + r * Math.sin(a0);
        const x1 = cx + r * Math.cos(a1), y1 = cy + r * Math.sin(a1);
        const large = Math.abs(a1 - a0) > Math.PI ? 1 : 0;
        this.batch(st).push("M" + n1(x0) + " " + n1(y0) + "A" + n1(r) + " " + n1(r) + " 0 " + large + " " + (a1 > a0 ? 1 : 0) + " " + n1(x1) + " " + n1(y1));
    }

    // A filled ring sector (annular wedge) between radii r0 < r1 and angles a0 < a1.
    wedge(st, cx, cy, r0, r1, a0, a1) {
        const p = (r, a) => n1(cx + r * Math.cos(a)) + " " + n1(cy + r * Math.sin(a));
        this.batch(st).push("M" + p(r0, a0) + "A" + n1(r0) + " " + n1(r0) + " 0 0 1 " + p(r0, a1) + "L" + p(r1, a1) + "A" + n1(r1) + " " + n1(r1) + " 0 0 0 " + p(r1, a0) + "Z");
    }

    // A soft round glow of colour `c` at peak opacity `o`.
    glow(cx, cy, r, c, o, z) {
        const id = "g" + (this.gradients++);
        this.defs.push('<radialGradient id="' + id + '" gradientUnits="userSpaceOnUse" cx="' + n1(cx) + '" cy="' + n1(cy) + '" r="' + n1(r) + '">'
            + '<stop offset="0" stop-color="' + c + '" stop-opacity="' + op(o) + '"/>'
            + '<stop offset="0.45" stop-color="' + c + '" stop-opacity="' + op(o * 0.28) + '"/>'
            + '<stop offset="1" stop-color="' + c + '" stop-opacity="0"/></radialGradient>');
        this.parts.push([z || 0, '<circle cx="' + n1(cx) + '" cy="' + n1(cy) + '" r="' + n1(r) + '" fill="url(#' + id + ')"/>']);
    }

    // A rectangle filled with a gradient (see paint()), at z.
    field(z, kind, geo, stops, x, y, w, h) {
        const fill = this.paint(kind, geo, stops);
        this.parts.push([z, '<rect x="' + n1(x) + '" y="' + n1(y) + '" width="' + n1(w) + '" height="' + n1(h) + '" fill="' + fill + '"/>']);
    }

    // A gradient to use as a stroke or fill: returns "url(#id)". geo is [cx, cy, r] (radial) or [x1, y1, x2, y2].
    paint(kind, geo, stops) {
        const id = "g" + (this.gradients++);
        const st = stops.map(s => '<stop offset="' + fixed(s[0], 3) + '" stop-color="' + s[1] + '" stop-opacity="' + op(s[2]) + '"/>').join("");
        this.defs.push(kind === "radial"
            ? '<radialGradient id="' + id + '" gradientUnits="userSpaceOnUse" cx="' + n1(geo[0]) + '" cy="' + n1(geo[1]) + '" r="' + n1(geo[2]) + '">' + st + "</radialGradient>"
            : '<linearGradient id="' + id + '" gradientUnits="userSpaceOnUse" x1="' + n1(geo[0]) + '" y1="' + n1(geo[1]) + '" x2="' + n1(geo[2]) + '" y2="' + n1(geo[3]) + '">' + st + "</linearGradient>");
        return "url(#" + id + ")";
    }

    // Final markup of the batches and loose parts, in z order (stable within a z).
    body() {
        const items = [];
        let order = 0;
        for (const b of this.batches.values()) {
            const st = b.st;
            let a = ' d="' + b.d.join("") + '"';
            a += st.f ? ' fill="' + st.f + '"' + (st.fo !== undefined && st.fo < 1 ? ' fill-opacity="' + op(st.fo) + '"' : "") : ' fill="none"';
            if (st.s) {
                a += ' stroke="' + st.s + '" stroke-width="' + fixed(st.w || 1, 2) + '"';
                if (st.o !== undefined && st.o < 1)
                    a += ' stroke-opacity="' + op(st.o) + '"';
                if (st.da)
                    a += ' stroke-dasharray="' + st.da + '"';
                if (st.cap)
                    a += ' stroke-linecap="' + st.cap + '"';
            }
            items.push([st.z || 0, order++, "<path" + a + "/>"]);
        }
        for (const p of this.parts)
            items.push([p[0], order++, p[1]]);
        items.sort((a, b) => a[0] - b[0] || a[1] - b[1]);
        return items.map(i => i[2]).join("\n");
    }
}

// ---- palette-derived colours -------------------------------------------------------------------

export function colours(pal) {
    const wall = mix(pal.bg, "#000000", 0.16);
    // Palettes differ in brightness (solid-gold's accentDim is far lighter than sourcerer's). Lines are
    // drawn in accentDim; where that is dark, lift it towards accent and strengthen opacities (`gain`),
    // so both palettes read at the same strength on their ground.
    const lum = luminance(pal.accentDim);
    const dark = Math.max(0, Math.min(1, (0.17 - lum) / 0.17));
    // The roles used as they are go through the same #rrggbb check as the mixed ones.
    const col = role => toHex(rgb(pal[role]));
    return {
        wall,
        gain: 1 + 0.35 * dark,
        ink: mix(pal.bg, "#000000", 0.52),
        dim: mix(pal.accentDim, pal.accent, 0.6 * dark),
        hot: col("accent"),
        edge: col("edge"),
        alt: col("bgAlt"),
        fg: col("fg"),
        spark: mix(pal.accent, pal.fg, 0.55),
        cool: mix(pal.accentDim, pal.edge, 0.5),
    };
}


// ---- shared finishing ---------------------------------------------------------------------------

// The strip under the bar's glass is flat ground: the glass brightens and sharpens what it blurs, so
// any line left there would turn into pattern behind the bar's text. Full strength to the bar's edge
// and the crown, then a short fade into the picture.
export function quietZone(ink, c, hw) {
    ink.field(90, "linear", [0, 0, 0, 130], [[0, c.wall, 1], [0.38, c.wall, 1], [1, c.wall, 0]], -hw, 0, 2 * hw, 130);
}

// Darkens towards the edges: an ellipse-ish falloff built from a radial gradient around (cx, cy).
export function vignette(ink, c, hw, cx, cy, r, inner, outer) {
    ink.field(80, "radial", [cx, cy, r], [[0, c.wall, 0], [inner, c.wall, 0], [1, c.wall, outer]], -hw, 0, 2 * hw, HEIGHT);
}

// ---- symmetry -------------------------------------------------------------------------------------

// A polyline reflected in the vertical axis.
export function mirror(pts) {
    return pts.map(p => [-p[0], p[1]]);
}
