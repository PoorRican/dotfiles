// The rules of windows/FocusBorder.qml without Quickshell or Hyprland: which angle turns the selected window's border
// gradient so that its bright end sits at the corner nearest the clock, and the Lua that sets it in the compositor.

// Hyprland draws a border gradient from evenly spaced stops and one angle, and the stop-1 end of the field sits at a
// corner of the window for exactly four angles (measured on a headless Hyprland 0.56.2, with
// the stops accent, accentDim, gradEnd): 30 degrees puts the bright end at the top-left corner and runs corner to
// corner to the bottom-right one; 150 top-right, 210 bottom-right, 330 bottom-left. Other angles are not diagonals:
// the field is 1 - sin(a) horizontal and sin(a) vertical, so 45 degrees leans towards the vertical.
export const ANGLES = Object.freeze({ tl: 30, tr: 150, br: 210, bl: 330 });

// Hyprland's `fullscreen` field of a window (`hyprctl clients -j`): 0 none, 1 maximized, 2 fullscreen, 3 both. A
// fullscreen window has no border, so there is nothing to turn.
const FULLSCREEN = [2, 3];

function number(value) {
    return typeof value === "number" && Number.isFinite(value) ? value : null;
}

// The two numbers of `value`, or null. Quickshell hands a JSON array over as an array-like object that is not an Array.
function pair(value) {
    if (value === null || typeof value !== "object" || !(value.length >= 2))
        return null;
    const a = number(value[0]);
    const b = number(value[1]);
    return a === null || b === null ? null : [a, b];
}

// The corner of the box x, y, w, h that is nearest the point cx, cy: "tl", "tr", "br" or "bl". On a tie the first of
// that order wins (a window exactly as wide as the screen has its top-left corner as nearest).
export function nearestCorner(x, y, w, h, cx, cy) {
    const corners = [["tl", x, y], ["tr", x + w, y], ["br", x + w, y + h], ["bl", x, y + h]];
    let best = "tl";
    let bestDistance = Infinity;
    for (const [name, px, py] of corners) {
        const d = (px - cx) * (px - cx) + (py - cy) * (py - cy);
        if (d < bestDistance - 1e-9) {
            bestDistance = d;
            best = name;
        }
    }
    return best;
}

// The angle for `window`, one object of `hyprctl clients -j` (geometry in the layout's logical px), on `monitor`
// ({ x, y, width, height, scale } of `hyprctl monitors -j`; width and height are device px). The clock is at the
// horizontal centre of the monitor, `clockY` px below its top. Null when there is nothing to turn: no usable window or
// monitor, a window that is not on the screen, or a fullscreen one.
export function chooseAngle(window, monitor, clockY) {
    if (window === null || typeof window !== "object" || monitor === null || typeof monitor !== "object")
        return null;
    if (window.mapped === false || window.hidden === true || FULLSCREEN.includes(window.fullscreen))
        return null;
    const at = pair(window.at);
    const size = pair(window.size);
    if (at === null || size === null)
        return null;
    const [x, y] = at;
    const [w, h] = size;
    const mx = number(monitor.x);
    const my = number(monitor.y);
    const mw = number(monitor.width);
    const scale = number(monitor.scale);
    if (w <= 0 || h <= 0 || mx === null || my === null || mw === null || mw <= 0)
        return null;
    const centre = mx + mw / (scale !== null && scale > 0 ? scale : 1) / 2;
    return ANGLES[nearestCorner(x, y, w, h, centre, my + clockY)];
}

// "rrggbb" of a colour given as { r, g, b } in 0..1 (a QML color).
export function hex(c) {
    const part = v => Math.max(0, Math.min(255, Math.round(v * 255))).toString(16).padStart(2, "0");
    return part(c.r) + part(c.g) + part(c.b);
}

// The Lua expression `Hyprland.dispatch` hands to the compositor: Hyprland runs a dispatch request as
// `return hl.dispatch(<expression>)`, so the expression is a function that sets the gradient with hl.config (the
// documented way to set it at run time) and returns the no-op dispatcher. `stops` are "rrggbb" strings, accent first.
// The selected group border wears the same gradient (the Lacquer block of configs/hypr/hyprland.lua sets both).
export function dispatchLua(stops, inactive, angle) {
    const colors = stops.map(c => "\"rgba(" + c + "ff)\"").join(", ");
    const gradient = "{ colors = { " + colors + " }, angle = " + angle + " }";
    return "(function() hl.config({ general = { col = { active_border = " + gradient + ", inactive_border = \"rgba(" + inactive + "ff)\" } }, "
        + "group = { col = { border_active = " + gradient + " } } }) return hl.dsp.no_op() end)()";
}
