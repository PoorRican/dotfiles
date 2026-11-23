// Pure logic of frames/: what the overlay draws on top of the windows and where. No Qt or Quickshell in here, so
// tests/cbox_shell_frames.test.mjs checks it with bun and the QML (Frames.qml, FrameLayer.qml, WindowFrame.qml, ...) only turns the
// numbers into items.
//
// Hyprland draws each window's border itself: 2 px, a three-stop gradient on the selected window, an edge-coloured
// line on the others. The overlay adds what Hyprland cannot draw, in the coordinates of the window's FRAME BOX: the outer edge of
// that border, which is the window's `at`/`size` grown by the border on every side.
//
//   corner accents  a 1 px line inset 5.5 px from the frame, running 64 px along both legs of each corner and then stepping out
//                   to join the frame line; on the selected window only, in the colours of its border gradient
//   cut corners     the four corners cut at 45 degrees, 16 px: the wedge is painted with the wallpaper behind it and the frame
//                   line is drawn along the cut. Possible only where the wallpaper is what lies behind the wedge
//   name plate      a notched plate on the top edge of terminal windows, carrying a short title in capitals

import * as Geo from "../deco/geometry.mjs";
import * as Rules from "../windows/focusborder.mjs";

// ---- numbers of the design ---------------------------------------------------------------------------------------------------

// All in px. `border` is the compositor's border_size (Lacquer block of configs/hypr/hyprland.lua).
export const GEOM = Object.freeze({
    border: 2,
    cut: 16,
    // The corner accents (the mockup's corner_accents(): inset of the centre line, length of the legs, the step out to the frame).
    accentInset: 5.5,
    accentLeg: 64,
    accentJog: 3.5,
    // The frame line is redrawn this far along both legs past the cut, over the compositor's own border (same colour), so that
    // the wedge's edge and the mitre of the cut line never touch an end of the line the compositor drew.
    extension: 8,
    // The wedge reaches this far past the cut line, into the line's own width (px along each leg: sqrt(2) is 1 px across).
    wedgeReach: Math.SQRT2,
    // The size of the square at each corner that the shapes of one corner lie in.
    cornerBox: 96,
    // The region of a corner another window must not lie in for the corner to be cut / drawn.
    cutProbe: 24,
    accentProbe: 90,
    // The name plate (mockup: 214 x 30 notched at 8 px, 112 px from the left edge, 9 px above the top edge).
    plateHeight: 30,
    plateMinWidth: 214,
    plateMaxWidth: 340,
    platePadding: 51,
    plateX: 112,
    plateRise: 9,
    plateCut: 8,
    plateRing: { thickFrom: 0, thickTo: 2, thinFrom: 4, thinTo: 5 },
    // A window smaller than this gets nothing drawn (the 1 x 1 helper windows of tools, tiny dialogs).
    minWidth: 240,
    minHeight: 120
});

// ---- Hyprland's gradient field ----------------------------------------------------------------------------------------------

// Hyprland draws a border gradient from evenly spaced stops and one angle (gradient.glsl, mirrored by the mockup's hypr_axis):
// the angle is folded into the first quadrant, the axes are flipped to match, and
//   progress = ny' * sin(a') + nx' * (1 - sin(a'))
// on the window's normalised box (nx = 0 at the left edge, ny = 0 at the top edge). With 30, 150, 210 and 330 degrees the weights
// are equal, so the field runs corner to corner with stop 1 at one corner (windows/focusborder.mjs ANGLES).
export function fieldAxis(angle) {
    const a = angle * Math.PI / 180;
    let fx = false;
    let fy = false;
    let fold = a;
    if (a > 4.71) {
        fy = true;
        fold = 6.28 - a;
    } else if (a > 3.14) {
        fx = true;
        fy = true;
        fold = a - 3.14;
    } else if (a > 1.57) {
        fx = true;
        fold = 3.14 - a;
    }
    const s = Math.sin(fold);
    return { fx, fy, a: 1 - s, b: s };
}

// The field at a point of the frame box (x, y in px from its top-left corner), 0 at stop 1 and 1 at the last stop.
export function fieldProgress(axis, w, h, x, y) {
    const nx = Math.min(1, Math.max(0, x / w));
    const ny = Math.min(1, Math.max(0, y / h));
    const p = (axis.fx ? 1 - nx : nx) * axis.a + (axis.fy ? 1 - ny : ny) * axis.b;
    return Math.min(1, Math.max(0, p));
}

// ---- OkLab: the colour space Hyprland interpolates its gradients in ----------------------------------------------------------

function toLinear(c) {
    return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
}

function fromLinear(c) {
    const v = c <= 0.0031308 ? 12.92 * c : 1.055 * Math.pow(c, 1 / 2.4) - 0.055;
    return Math.min(1, Math.max(0, v));
}

// { r, g, b } in 0..1 (sRGB) -> [L, a, b].
export function toOklab(c) {
    const r = toLinear(c.r);
    const g = toLinear(c.g);
    const b = toLinear(c.b);
    const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    return [
        0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
        1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
        0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    ];
}

export function fromOklab(lab) {
    const l = Math.pow(lab[0] + 0.3963377774 * lab[1] + 0.2158037573 * lab[2], 3);
    const m = Math.pow(lab[0] - 0.1055613458 * lab[1] - 0.0638541728 * lab[2], 3);
    const s = Math.pow(lab[0] - 0.0894841775 * lab[1] - 1.2914855480 * lab[2], 3);
    return {
        r: fromLinear(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
        g: fromLinear(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
        b: fromLinear(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
    };
}

// The colour of the border gradient at `progress` (0..1): `stops` ({ r, g, b } each) evenly spaced, interpolated in OkLab.
export function fieldColor(stops, progress) {
    if (stops.length === 1)
        return { r: stops[0].r, g: stops[0].g, b: stops[0].b };
    const t = Math.min(1, Math.max(0, progress)) * (stops.length - 1);
    const i = Math.min(stops.length - 2, Math.floor(t));
    const f = t - i;
    const p = toOklab(stops[i]);
    const q = toOklab(stops[i + 1]);
    return fromOklab([p[0] + (q[0] - p[0]) * f, p[1] + (q[1] - p[1]) * f, p[2] + (q[2] - p[2]) * f]);
}

// A linear gradient over `rect` ({ x0, y0, x1, y1 }, frame box px) that shows the field: from the point of the rect where the
// field is lowest to the point where it is highest, along the field's own direction. Returns the points `x1 y1 x2 y2` (the
// rect's own coordinates minus `origin`, [ox, oy]) and the two colours, so a Band with two stops draws the field exactly there
// (the field is linear in px; only the OkLab curve is straightened over the span, which is short).
export function fieldGradient(axis, w, h, rect, stops, origin) {
    // d(progress)/dx and /dy.
    const gx = (axis.fx ? -1 : 1) * axis.a / w;
    const gy = (axis.fy ? -1 : 1) * axis.b / h;
    const corners = [[rect.x0, rect.y0], [rect.x1, rect.y0], [rect.x1, rect.y1], [rect.x0, rect.y1]];
    let lo = corners[0];
    let hi = corners[0];
    let pLo = Infinity;
    let pHi = -Infinity;
    for (const c of corners) {
        const p = c[0] * gx + c[1] * gy;
        if (p < pLo) {
            pLo = p;
            lo = c;
        }
        if (p > pHi) {
            pHi = p;
            hi = c;
        }
    }
    // From lo, `dist` px along the gradient reach the field's value at hi.
    const g = Math.sqrt(gx * gx + gy * gy);
    const ux = gx / g;
    const uy = gy / g;
    const dist = (pHi - pLo) / g;
    const ox = origin ? origin[0] : 0;
    const oy = origin ? origin[1] : 0;
    return {
        x1: lo[0] - ox,
        y1: lo[1] - oy,
        x2: lo[0] + ux * dist - ox,
        y2: lo[1] + uy * dist - oy,
        c0: fieldColor(stops, fieldProgress(axis, w, h, lo[0], lo[1])),
        c1: fieldColor(stops, fieldProgress(axis, w, h, hi[0], hi[1]))
    };
}

// ---- polygons ------------------------------------------------------------------------------------------------------------------

// The polygon of a polyline drawn `width` px wide: mitred joins, square ends. [[x, y], ...] in, one closed polygon out.
export function thicken(line, width) {
    const half = width / 2;
    const n = line.length;
    const normals = [];
    for (let i = 0; i < n - 1; ++i) {
        const dx = line[i + 1][0] - line[i][0];
        const dy = line[i + 1][1] - line[i][1];
        const len = Math.hypot(dx, dy);
        normals.push([dy / len, -dx / len]);
    }
    const left = [];
    const right = [];
    for (let i = 0; i < n; ++i) {
        let nx;
        let ny;
        let scale = half;
        if (i === 0) {
            [nx, ny] = normals[0];
        } else if (i === n - 1) {
            [nx, ny] = normals[n - 2];
        } else {
            const p = normals[i - 1];
            const q = normals[i];
            const mx = p[0] + q[0];
            const my = p[1] + q[1];
            const ml = Math.hypot(mx, my);
            nx = mx / ml;
            ny = my / ml;
            scale = half / (nx * p[0] + ny * p[1]);
        }
        left.push([line[i][0] + nx * scale, line[i][1] + ny * scale]);
        right.push([line[i][0] - nx * scale, line[i][1] - ny * scale]);
    }
    return left.concat(right.reverse());
}

// The centre of a 1 px row or column: a coordinate the line must sit on so that it is one crisp row of pixels.
function crisp(v) {
    return Math.round(v - 0.5) + 0.5;
}

// The shapes of the top-left corner of a frame box whose corners are cut by `cut` px (0: square), as polygons in the box's own
// px. The other corners are this one mirrored (mirror()).
//   wedge   what the cut takes away, plus the wedgeReach under the line: painted with the wallpaper behind it
//   line    the frame line (2 px) along the cut and `extension` px past it along both legs, over the compositor's border
//   accent  the 1 px corner accent
export function cornerShapes(cut) {
    const g = GEOM;
    const bw = g.border;
    const out = { wedge: null, line: null, accent: null, accentLine: null };
    const k = Math.SQRT2 - 1;
    const d = g.accentInset;
    let centre;
    if (cut > 0) {
        const e = g.extension;
        const edge = bw * k;
        out.wedge = [[0, 0], [cut + g.wedgeReach, 0], [0, cut + g.wedgeReach]];
        out.line = [[0, cut + e], [0, cut], [cut, 0], [cut + e, 0], [cut + e, bw], [cut + edge, bw], [bw, cut + edge], [bw, cut + e]];
        const ta = [d, cut + d * k];
        const tb = [cut + d * k, d];
        const pa = [d, crisp(ta[1] + g.accentLeg)];
        const pb = [crisp(tb[0] + g.accentLeg), d];
        centre = [[d - g.accentJog, pa[1]], pa, ta, tb, pb, [pb[0], d - g.accentJog]];
    } else {
        const pa = [d, crisp(d + g.accentLeg)];
        const pb = [crisp(d + g.accentLeg), d];
        centre = [[d - g.accentJog, pa[1]], pa, [d, d], pb, [pb[0], d - g.accentJog]];
    }
    out.accentLine = centre;
    out.accent = thicken(centre, 1);
    return out;
}

// A polygon of the top-left corner moved to corner `which` of a box of w x h ("tl", "tr", "br", "bl"). The result is in the
// coordinates of the whole box; mirror(..., size, size) with the corner's own square puts it in that square's.
export function mirror(polygon, which, w, h) {
    const sx = which === "tr" || which === "br";
    const sy = which === "bl" || which === "br";
    return polygon.map(p => [sx ? w - p[0] : p[0], sy ? h - p[1] : p[1]]);
}

// Where the square of `size` px of corner `which` of a w x h box lies in box coordinates.
export function cornerOrigin(which, w, h, size) {
    return [which === "tr" || which === "br" ? w - size : 0, which === "bl" || which === "br" ? h - size : 0];
}

// ---- the name plate ------------------------------------------------------------------------------------------------------------

// The outline and the rings of the plate (all in the plate's own px): the shape is the octagon of an 8 px cut, the frame is a 2 px
// line, a 2 px gap and a 1 px line inside it (the mockup's offset 1.0 / 4.5 strokes).
export function plateShapes(w, h) {
    const g = GEOM;
    const cuts = { tl: g.plateCut, tr: g.plateCut, br: g.plateCut, bl: g.plateCut };
    const outline = Geo.outline(w, h, cuts, false, 0);
    return {
        outline: outline.points,
        thick: Geo.ring(outline.points, g.plateRing.thickFrom, g.plateRing.thickTo),
        thin: Geo.ring(outline.points, g.plateRing.thinFrom, g.plateRing.thinTo)
    };
}

// ---- what a plate says -----------------------------------------------------------------------------------------------------------

const TERMINAL_CLASSES = ["com.mitchellh.ghostty", "ghostty"];

// Editors: the plate names the file they hold.
const EDITORS = new Set(["hx", "helix", "nvim", "vim", "vi", "view", "nano", "micro", "emacs", "kak", "kakoune"]);

// Wrappers in front of the command that is meant.
const WRAPPERS = new Set(["sudo", "doas", "env", "time", "nice", "command", "exec"]);

// Terminal windows: the ones that carry a plate.
export function isTerminal(appId) {
    return TERMINAL_CLASSES.includes(String(appId || "").toLowerCase());
}

function baseName(path) {
    const trimmed = String(path).replace(/\/+$/, "");
    const slash = trimmed.lastIndexOf("/");
    return slash >= 0 ? trimmed.slice(slash + 1) : trimmed;
}

// What the plate of a terminal window shows, from the window's title as Hyprland reports it, or null for no plate.
//
// A terminal's title is whatever the program running in it says: Ghostty's shell integration sets it to the command line while
// one runs ("hx collector.rs", "journalctl -fu collector"), and to the directory at the prompt ("~/dotfiles"); an editor may set
// its own ("collector.rs (~/src) - NVIM"), and TUIs set free text ("Claude Code"). The plate is short, so it names the one thing
// that identifies the window:
//   an editor        the file it holds (the last argument that is not a flag), the editor's name when it holds none
//   a command        the command's name without arguments, a leading sudo/env... skipped
//   a directory      its last component ("~" for home)
//   anything else    the text, without the glyph prefixes that spinners and status icons put in front of it
// The result keeps its case; the plate's type role sets capitals. At most 64 characters; the plate elides what does not fit its
// width (in the middle, so a file name keeps its extension).
export function plateText(appId, title) {
    let text = String(title === undefined || title === null ? "" : title).replace(/[\u0000-\u001f\u007f]+/g, " ").trim();
    // Glyph prefixes: spinners, status icons, emoji (Ghostty's default title is a ghost).
    text = text.replace(/^[^\p{L}\p{N}~/.$_-]+/u, "").trim();
    if (text === "")
        return isTerminal(appId) ? "ghostty" : null;

    // An editor's own title: "file + (~/dir) - NVIM", "file (~/dir) - VIM".
    const own = /^(.*?)(?: [+\-=!?]+)?(?: \(.*\))?(?: \(\d+ of \d+\))? - (?:n?vim|helix|kakoune|emacs|micro)\b.*$/i.exec(text);
    if (own !== null) {
        const file = own[1].trim();
        const name = file === "" || file === "[No Name]" ? "" : baseName(file);
        if (name !== "")
            return clip(name);
    }

    // user@host: path, or a path: the directory.
    const host = /^[\w.-]+@[\w.-]+:\s*(.*)$/.exec(text);
    const path = host !== null ? host[1].trim() : text;
    if (host !== null && path === "")
        return clip(text);
    if (/^(~|\/)\S*$/.test(path))
        return clip(path === "~" || path === "/" ? path : baseName(path));

    // A command line.
    const tokens = text.split(/\s+/);
    let i = 0;
    while (i < tokens.length - 1 && WRAPPERS.has(baseName(tokens[i])))
        ++i;
    const first = baseName(tokens[i]);
    const args = tokens.slice(i + 1);
    if (EDITORS.has(first)) {
        const files = args.filter(t => !t.startsWith("-") && !t.startsWith("+") && !/^[A-Za-z0-9_]+=/.test(t));
        return clip(files.length > 0 ? baseName(files[files.length - 1]) : first);
    }
    // A single lowercase word is a command; so is one followed by arguments that look like arguments.
    if (/^[a-z0-9][a-z0-9._+-]*$/.test(first) && (args.length === 0 || args.some(t => /^-|[/.=~]/.test(t))))
        return clip(first);
    return clip(text);
}

function clip(text) {
    return text.length > 64 ? text.slice(0, 63) + "\u2026" : text;
}

// The texts the plates of `windows` show, one per terminal window that has one (the caller measures them: a plate is as wide as
// its text, and measuring is a side effect that has no place in the layout itself).
export function plateTexts(windows) {
    const texts = [];
    for (const window of windows) {
        if (!isTerminal(window.appId))
            continue;
        const text = plateText(window.appId, window.title);
        if (text !== null && texts.indexOf(text) < 0)
            texts.push(text);
    }
    return texts;
}

// ---- which windows are on show, what covers what --------------------------------------------------------------------------------

// The frame box of a window of `hyprctl clients -j` (at and size are the window's surface; the compositor's border lies around
// it) relative to its monitor's top-left corner, in layout px.
export function frameBox(window, monitor) {
    const b = GEOM.border;
    return {
        x: Math.round(window.at[0] - monitor.x) - b,
        y: Math.round(window.at[1] - monitor.y) - b,
        w: Math.round(window.size[0]) + 2 * b,
        h: Math.round(window.size[1]) + 2 * b
    };
}

function overlaps(a, b) {
    return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
}

// The stacking of the windows the compositor draws, as one number (higher is drawn later, so above): the tiled windows, then the
// floating ones with the most recently focused topmost, then pinned ones, the windows of a shown scratchpad, a fullscreen one.
// Hyprland sends no stacking order; a floating window is raised when it takes focus, so focus recency stands for it.
export function stacking(window) {
    let z = 0;
    if (window.floating)
        z = 1000 - Math.min(900, Math.max(0, window.focusHistory));
    if (window.pinned)
        z += 2000;
    if (window.special)
        z += 4000;
    if (window.fullscreen > 0)
        z += 8000;
    return z;
}

// Whether the window is drawn on `monitor` now: on the workspace that is showing there, or on the scratchpad shown over it.
export function onShow(window, monitor) {
    if (window.mapped === false || window.monitor !== monitor.id)
        return false;
    if (window.special)
        return monitor.special !== "" && window.workspaceName === monitor.special;
    return window.workspaceId === monitor.workspace;
}

// A fingerprint of everything about a window that moves it, hides it or changes how it is stacked, and nothing else (not its
// title, not which window has focus): two readings with the same fingerprint mean the window has not changed.
export function fingerprint(window) {
    return [window.address, window.monitor, window.workspaceId, window.workspaceName, window.floating ? 1 : 0, window.pinned ? 1 : 0,
        window.fullscreen, window.grouped, window.mapped === false ? 0 : 1, Math.round(window.at[0]), Math.round(window.at[1]),
        Math.round(window.size[0]), Math.round(window.size[1])].join("|");
}

// The rectangle the bar and the crown take from the top of the monitor: [{ x, y, w, h }, ...] (empty when the bar is not there).
export function barZone(monitor, crown) {
    const top = monitor.reserved[1];
    if (!(top > 0))
        return [];
    const zones = [{ x: 0, y: 0, w: monitor.width, h: top }];
    if (crown)
        zones.push({ x: monitor.width / 2 - crown.outerHalf, y: top, w: 2 * crown.outerHalf, h: crown.depth });
    return zones;
}

const CORNERS = ["tl", "tr", "br", "bl"];

// Everything the overlay draws for `monitor`, one entry per window that is on show, topmost last:
//
//   windows   [{ address, appId, title, at, size, floating, pinned, special, fullscreen, grouped, focusHistory, workspaceId,
//             workspaceName, monitor, mapped }] (hyprctl clients -j, reduced; WindowInfo gives every one of these)
//   monitor   { id, x, y, width, height, reserved: [l, t, r, b], workspace, special }; width and height in layout px;
//             `special` is the name of the scratchpad shown on it or ""
//   context   { selected: address or "", clockY, crown, accents, plates, cuts, wallpaper }; clockY is the clock's height on the
//             monitor (windows/FocusBorder.qml: the border gradient's bright end is turned towards it)
//   measure   text -> the plate's width in px for that text (the plate grows with its text, up to GEOM.plateMaxWidth)
//
// An entry: { address, box: { x, y, w, h }, selected, angle, cut: 0 or 16 (all four corners alike), corners: { tl, tr, br, bl }
// (each true when that corner is drawn: not under a window above), accents, plate: null or { text, x, y, w, h, show } }.
//
// What is left out, and why:
//   - everything, when a window on the monitor is fullscreen (the compositor hides the overlay's layer then anyway);
//   - a window below GEOM.minWidth x minHeight (tool helper windows);
//   - the cut of a window, when anything but the wallpaper can lie behind one of its corners: another window below it, the bar,
//     a scratchpad shown over the desktop (it dims what is behind it), a group's tab bar. Then all four corners stay square: a
//     window with some corners cut and others not looks broken, and the user would rather have square corners than a patch;
//   - a corner (its accent, its cut) that another window above covers; a plate that one covers or the bar overlaps.
export function layout(windows, monitor, context, measure) {
    const shown = [];
    for (const window of windows) {
        if (!onShow(window, monitor) || !(window.at && window.size))
            continue;
        const box = frameBox(window, monitor);
        shown.push({ window, box, z: stacking(window) });
    }
    if (shown.some(e => e.window.fullscreen === 2 || e.window.fullscreen === 3))
        return [];

    const bar = barZone(monitor, context.crown);
    const drawn = shown.filter(e => e.box.w >= GEOM.minWidth && e.box.h >= GEOM.minHeight);
    // Bottom to top; windows of equal stacking keep their order.
    drawn.sort((a, b) => a.z - b.z);

    const entries = [];
    for (const e of drawn) {
        const { window, box } = e;
        const selected = context.selected !== "" && window.address === context.selected;
        const cutAllowed = context.cuts && context.wallpaper && monitor.special === "" && window.grouped === 0 && window.fullscreen === 0;

        // Windows that are drawn above / below this one and overlap a region of it.
        const above = region => shown.some(o => o !== e && o.z > e.z && overlaps(region, o.box));
        const below = region => shown.some(o => o !== e && o.z <= e.z && overlaps(region, o.box));
        const regionAt = (which, size) => {
            const [ox, oy] = cornerOrigin(which, box.w, box.h, size);
            return { x: box.x + ox, y: box.y + oy, w: size, h: size };
        };

        let cut = 0;
        if (cutAllowed) {
            cut = GEOM.cut;
            for (const which of CORNERS) {
                const probe = regionAt(which, GEOM.cutProbe);
                // The corner must lie on the monitor, clear of the bar, and nothing but the wallpaper may be behind it.
                const onScreen = probe.x >= 0 && probe.y >= 0 && probe.x + probe.w <= monitor.width && probe.y + probe.h <= monitor.height;
                if (!onScreen || bar.some(z => overlaps(probe, z)) || shown.some(o => o !== e && o.z <= e.z && overlaps(probe, o.box) && o.window.fullscreen === 0)) {
                    cut = 0;
                    break;
                }
            }
        }

        const corners = {};
        for (const which of CORNERS)
            corners[which] = !above(regionAt(which, GEOM.accentProbe));

        let plate = null;
        if (context.plates && isTerminal(window.appId) && window.grouped === 0) {
            const text = plateText(window.appId, window.title);
            if (text !== null) {
                const w = Math.min(GEOM.plateMaxWidth, Math.max(GEOM.plateMinWidth, Math.ceil(measure(text)) + 2 * GEOM.platePadding));
                if (box.w >= w + 2 * GEOM.plateX) {
                    const rect = { x: box.x + GEOM.plateX, y: box.y - GEOM.plateRise, w, h: GEOM.plateHeight };
                    plate = {
                        text,
                        x: GEOM.plateX,
                        y: -GEOM.plateRise,
                        w,
                        h: GEOM.plateHeight,
                        show: !above(rect) && !bar.some(z => overlaps(rect, z))
                    };
                }
            }
        }

        entries.push({
            address: window.address,
            box,
            selected,
            angle: Rules.ANGLES[Rules.nearestCorner(window.at[0] - monitor.x, window.at[1] - monitor.y, window.size[0], window.size[1], monitor.width / 2, context.clockY)],
            cut,
            corners,
            accents: context.accents && selected,
            plate
        });
    }
    return entries;
}
