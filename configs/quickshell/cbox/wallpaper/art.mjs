// Procedural wallpapers: SVG text from the eight palette colours and a screen size.
//
// svg(name, palette, width, height) is pure: the same inputs give the same text, no bitmap, no
// randomness beyond a fixed-seed hash. Three designs, all centred on the clock that hangs from the
// bar's middle, so each is symmetric about the screen's vertical axis, which is where two tiled
// windows leave a gap:
//
//   sunburst  a data dial: terraced blades, hairline rays, instrument rings and gauge arcs fanning
//             out from the half-sun under the crown
//   circuit   data traces run in from the screen edges and stop at the setbacks of a stepped tower on
//             the axis; the tower's contours terrace its body; a three-lane bus runs down the gap
//   skyline   layered setback towers, the tallest on the axis, under a sky of stacked chevrons whose
//             apexes line up on the clock
//
// Everything is drawn in "design units": the design is 1440 units tall, centred on x = 0, and scaled
// to the real height; the horizontal extent follows the real aspect ratio. The top 44 units (under
// the bar's glass) are flat ground. Only what Qt's SVG renderer has is used (paths, gradients,
// opacity, dashes): no clipPath, mask, filter, pattern or text.
//
// Palette roles: bg (ground), accentDim (structure), accent (the few nodes), fg (node cores), bgAlt
// (a tone). The field stays dark so glass laid over it reads.

import { HEIGHT, Ink, colours, n1 } from "./ink.mjs";
import { circuit } from "./circuit.mjs";
import { skyline } from "./skyline.mjs";
import { sunburst } from "./sunburst.mjs";

export const NAMES = ["sunburst", "circuit", "skyline"];
// What the Settings key `wallpaper` accepts: "none" draws nothing.
export const CHOICES = ["none"].concat(NAMES);

const DESIGNS = { sunburst, circuit, skyline };

// The smallest and largest side svg() writes into its geometry: the viewBox and the root width and
// height. It is a limit on the SVG, not a cap on any raster: the Image items that rasterise it choose
// their own sourceSize, which nothing here limits. Past the limit the SVG keeps its clamped shape, so a
// larger sourceSize would stretch it; no output is that big (8K is 7680 px).
//
// side() reads its argument as a number, so a numeric string counts and is rounded, and then:
// NaN, text that is not a number and undefined give MIN_SIZE (as do 0, null, -Infinity and anything
// below it), +Infinity and anything above give MAX_SIZE. That is how a size that is not one yet (0 or
// NaN before a layer is configured) is kept from becoming a coordinate: NaN in path data makes Qt's
// SVG parser truncate the path.
export const MIN_SIZE = 16;
export const MAX_SIZE = 16384;

function side(v) {
    const n = Math.round(Number(v));
    return Number.isNaN(n) ? MIN_SIZE : Math.max(MIN_SIZE, Math.min(MAX_SIZE, n));
}

// The ground colour of a design: what the window shows before the raster arrives.
export function ground(pal) {
    return colours(pal).wall;
}

// The SVG text of design `name` in palette `pal` for a raster of width x height pixels.
export function svg(name, pal, width, height) {
    if (NAMES.indexOf(name) < 0)
        throw new Error("unknown wallpaper " + name);
    const w = side(width), h = side(height);
    const scale = h / HEIGHT;
    const hw = w / scale / 2;
    const c = colours(pal);
    const ink = new Ink();
    ink.parts.push([-100, '<rect x="' + n1(-hw) + '" y="0" width="' + n1(2 * hw) + '" height="' + HEIGHT + '" fill="' + c.wall + '"/>']);
    DESIGNS[name](ink, c, hw);
    return '<svg xmlns="http://www.w3.org/2000/svg" width="' + w + '" height="' + h + '" viewBox="' + n1(-hw) + " 0 " + n1(2 * hw) + " " + HEIGHT + '">'
        + "<defs>" + ink.defs.join("") + "</defs>\n" + ink.body() + "</svg>";
}
