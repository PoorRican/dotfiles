pragma Singleton

import QtQuick
import Quickshell
import "geometry.mjs" as Geo
import qs

// The few geometry helpers that surfaces call directly; the rest of deco/ is items.
Singleton {
    // The glass of the bar as one polygon for GlassSheet / CutShape `points` and
    // `sides`: the bar's rectangle with the crown stepped out of its lower edge and
    // whatever hangs from it. `width` is the bar's (the screen's); `attach` lists
    // the crown, the calendar shaft and drop-downs:
    //
    //   Deco.barOutline(screen.width, [
    //       { kind: "crown" },                                  // or { kind: "shaft", bottom: 460 }
    //       { kind: "drop", x0: 2900, x1: 3340, bottom: 224 }   // x and bottom in bar pixels
    //   ])
    //
    // Returns { points, sides }; side names are "top", "left", "right", "bar" (the
    // flat lower edge), "crown" (the clock's steps) and "drop" (calendar and
    // drop-downs). Draw one line per group with CutShape's `attached` naming the
    // sides to leave out (README: the bar).
    function barOutline(width: real, attach: var): var {
        return Geo.barOutline(width, Theme.barHeight, Theme.crown, Theme.cut, attach);
    }
}
