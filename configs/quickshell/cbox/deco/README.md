# deco: the Lacquer look

Everything a surface needs to look like Lacquer, an art-deco coded look on dark translucent glass. Import it with `import qs.deco`; the numbers it uses are in `Theme.qml` (tokens), under the names the approved mockups gave them (the mockups' CSS variables). Where the mockup of the controls and the mockup of the sheets disagreed, the sheets won, and `Theme.qml` is the reference now.

Restyling a surface means replacing its rectangles, borders and `RoleText { role: "code" }` defaults with the items below and the tokens in `Theme`. Draw nothing with `Rectangle { border }` except plain 1 px rules.

## The grammar

**Colour.** Only the eight palette colours (`bg bgAlt edge fg muted accent accentDim urgent`), transparency, and mixes of them. The mixes the mockups name are in `Theme`: `fg2` (secondary text), `mutedT` (quiet text), `accT` and `urgT` (accent and urgent as text), `ink` (deepest plane), `lit` and `rimQ` (lit and quiet hairlines), `gradEnd`, `acc10/16/28`, `urg14`, `sheen`, `glassSheet`, `glassPopup`, `glassCritical`. Never write a hex colour.

**Corners.** One 45° cut at two sizes: `Theme.cut` (16) on windows and sheets, `Theme.cutSmall` (8) on cards and inputs. On small controls (buttons, toggles, chips, cells) the 8 px cut is drawn as two 4 px stairs (`stair: true`). A corner that touches the bar or a screen edge stays square (`attached`).

**Lines.** One system, measured inward from the edge:

| | what | when |
|---|---|---|
| secondary | one 1 px line, `edge` (lit on the leading edge of a sheet) | everything |
| primary | the rim, then 2 px `accent`, a 3 px gap, 1 px `accentDim` | only free-floating surfaces that take focus: the panel, the switcher, the critical popup, the selected window |

Drop-downs are not free floating: they take the secondary line, lit, fading in from the bar seam. A card takes the pair only when selected (no rim, so it starts at the edge).

**Ornament** is allowed in five places and nowhere else: the clock's crown (steps and half-sun), the inlay between bar segments, the selected window's corners, the selected-tab marker (accent underline and a diamond) and the skyscraper drawing in the panel. Diamonds are also the knob, thumb and agent-state marks, which are controls, not decoration.

**Glass.** Surfaces are `ink` at 0.78 alpha (popups 0.80) over a compositor blur, with a lit hairline on the leading edge and their own soft shadow. Leading edge: right for the panel, left for popups, bottom for the bar and drop-downs, top for the switcher. QML never blurs; see "Compositor side".

**Type.** Four families, one job each, through `RoleText`:

| role | family, size, weight, tracking | for |
|---|---|---|
| `display` | Poiret One 38, .05em | the clock only |
| `numeral` | Poiret One 46, .14em | large numerals (the calendar's year) |
| `heading` | Josefin Sans 12/600, .30em, capitals | section headings, the date under the clock |
| `tab` | Josefin Sans 12/600, .16em, capitals | tabs |
| `buttonLarge`, `button` | Josefin Sans 13 / 12, 600, .24em / .22em, capitals | buttons |
| `label` | Josefin Sans 12/600, .20em, capitals | field labels, chips, choice cells, plates |
| `caption` | Josefin Sans 10/600, .22em, capitals | captions, tiny tags |
| `title` | Jost 22/500 | popup titles |
| `subtitle` | Jost 18/500 | card titles |
| `body` | Jost 18/400, line 1.6 | reading text |
| `value` | Jost 16/500, .03em | values, row labels |
| `note` | Jost 14/400, line 1.45 | explanations |
| `code` | JetBrainsMono Nerd Font 14, hinted | code, paths; the default role |
| `icon` | JetBrainsMono Nerd Font 16, hinted | glyph icons |

Colours go with roles by habit: `fg` for values and body, `fg2` for labels and secondary text, `mutedT` for captions and notes, `accT` for the accented word, `urgT` for urgent. Qt sizes fonts in whole pixels, so the mockups' 11.5, 12.5, 13.5 and 17.5 are 12, 13, 14 and 18.

## The items

All in `qs.deco`. Positions and sizes are yours (`x y width height`); put surfaces on whole pixels so that straight lines are one crisp row.

| item | what it is | main properties |
|---|---|---|
| `CutShape` | the box with cut corners: fill, secondary or primary frame, lit or fading lines | `cut stair steps attached cutTopLeft.. points sides` · `fillColor sheenColor` · `frame` ("none" "secondary" "primary") `rim lineColor accentColor dimColor lit litColor litSpan fadeLength fadeStart fadeAlpha fadeFrom` |
| `GlassSheet` | tint + sheen + frame + own soft shadow; content goes inside | `elevation` (1 bar, 2 panel/drop-down/switcher, 3 popup) `tint shadow` + all of CutShape's · `marginLeft/Top/Right/Bottom` (the shadow's room) |
| `Shadow` | the soft shadow alone (inside GlassSheet) | `elevation cuts points` · `peak` |
| `Card` | the 8 px cut card of the switcher | `selected hovered cut`; content inside |
| `Button` | stair-cut button: normal, hover, pressed, disabled; quiet, primary or ghost | `label kind` ("quiet": accent outline, "primary": solid, "ghost": edge line, secondary label, accent on hover) `toggled danger marked flat` (ghost only: no line until hovered) `size` ("compact" 28, "regular" 36, "large" 44) `role` · `clicked()` |
| `Toggle` | 64×30 switch with a diamond knob | `checked` · `toggled(value)` |
| `Slider` | track, accent bar, ticks and diamond thumb | `value from to stepSize ticks live` · `moved(value)` |
| `Choice` | N-way segmented choice, chosen cell solid accent | `value options cellWidth` · `picked(value)` |
| `RoleText` | text in a type role | `role` (default `code`); everything of `Text` |
| `Icon` | a Nerd Font glyph, or a drawn icon | `glyph` or `name` ("memory", "pill", "pill-full"), `color size` |
| `DiamondMark` | the diamond marks | `kind` ("solid" "hollow" "rising") `color size` |
| `Inlay` | rule with end diamonds and a chevron frieze | `direction` ("right" "left") `color dimColor` |
| `Sunburst` | half-sun, thin arc and alternating rays, clipped | `rays arc discRadius arcRadius innerRadius rayLength shortRayLength rayStep` |
| `Skyscraper` | the faint skyline drawing | `drawScale color` |
| `Band` | one flat polygon fill inside a `Shape`; what everything above is built from | `polygons color stops x1 y1 x2 y2 radial` |
| `Deco` (singleton) | `Deco.barOutline(width, attach)`: the bar, its crown and drop-downs as one polygon | |

`Button`, `Toggle`, `Slider` and `Choice` never change their own state: they follow the property you bind and answer a click with a signal, like `ToggleRow` (`settings/`).

### Lines are filled rings, never strokes

`QtQuick.Shapes` strokes cannot take a gradient or a fade, and cannot sit on whole pixels. So no line in the shell is a stroke: a line is the area between a polygon and the same polygon inset by 1 px (`geometry.mjs: ring`, `band`), filled with a colour or a `LinearGradient` (`Band`). A fade is a gradient from transparent to the colour; the lit rim is a gradient from `lit` to `edge`. Do the same in new drawings: build polygons with `geometry.mjs` (tested in `geometry.test.mjs`) and put them in a `Band`. The `Shape` should use `preferredRendererType: Shape.CurveRenderer`.

### Sheets in practice

```qml
GlassSheet {                       // the side panel
    width: 560; height: 700
    elevation: 2
    frame: "primary"; lit: "right"
    RoleText { x: 26; y: 18; role: "tab"; text: "executive-assistant"; color: Theme.accT }
}

GlassSheet {                       // a drop-down hanging from the bar
    width: 440; height: 160
    attached: "top"                // square top corners, no top line, no shadow above
    lineColor: Theme.lit
    fadeLength: 40; fadeStart: 6; fadeAlpha: 0.8
}
```

The sheet is exactly its box; the shadow lies outside it. The layer-shell window must be larger by `marginLeft/Top/Right/Bottom` (0 on attached edges), and everything in that margin is transparent apart from the shadow (alpha at most 0.40 next to the sheet, measured). A surface that must be exactly transparent outside its shape sets `shadow: false`. Content is not clipped to the cut corners; keep it inside them.

The bar is one polygon so that the compositor blurs a single shape, with no seam where the crown or a drop-down joins it. Build it with `Deco.barOutline`, give it to a `GlassSheet` as `points` and `sides`, and draw each group of lines with an overlay `CutShape` that skips the others through `attached` (any side name works): `top left right crown drop` leaves the flat `bar` edge for the `rimQ` hairline, `top left right bar drop` leaves the crown's steps for `accentDim`, `top left right bar crown` leaves the drop-downs for the fading `lit` line. `Board.qml` section 06 does exactly that. The bar is `Theme.barHeight` (44) tall and the crown's dimensions are `Theme.crown`; the clock is `RoleText { role: "display" }` and the half-sun a `Sunburst` with `rays: false`.

## Where it differs from the mockups

- Type sizes are whole pixels (see Type) and Poiret One's 0.45 px text stroke is four faint copies of the text behind it (`RoleText.stroke`).
- The soft shadow is twelve stacked rings, not a blurred copy: the same falloff, a little coarser.
- The chosen cell of a `Choice` follows the group's stair corners instead of overdrawing them; the slider's accent bar is 4 px on whole pixels (the mockup's sits half a pixel off).
- A `Button` defaults to 28 px high (`size: "compact"`), the height that fits the rows the shell's buttons already sit in; the mockups' 36 and 44 px are `"regular"` and `"large"`.

## Compositor side

The shell only draws; the compositor does the rest, for every surface whose namespace starts with `cbox-`:

- layer rule `blur` with `ignore_alpha` = `Theme.blurAlphaThreshold` (0.6): the tint (0.78, popups 0.80) is above it everywhere inside a sheet and the shadow (at most `Theme.shadowAlphaMax`, 0.45) is below it, so the blur follows the shape, cut corners included;
- global `decoration:blur` close to `Theme.glassBackdrop` (blur 8, saturate 1.35, brightness 2.0, contrast 1.4); Hyprland's blur settings are global, so these are a compromise for every surface;
- the selected window's border: accent, accentDim, `gradEnd` at the angle for the corner nearest the clock (`Theme.windowBorderAngles`); other windows a 1 px `edge` line, dimmed to `Theme.windowDim`.

## Fonts

Poiret One, Josefin Sans and Jost come from Home Manager (`my.cboxShell.fonts` in `nix/modules/cbox-shell.nix`, the `google-fonts` package with just those three families); JetBrainsMono Nerd Font from `hyprland-desktop.nix`. Josefin Sans and Jost are variable fonts and Qt picks the named instance for a CSS weight (verified for 400, 500, 600 and 700). To test in a scratch environment point `FONTCONFIG_FILE` at a file that includes `/etc/fonts/fonts.conf` and adds `<dir>` of the built font store path.

## Checking a change

`geometry.test.mjs` covers the geometry: `bun test configs/quickshell/cbox/deco`.

`Board.qml` is the style board: every item above in the current palette, laid out like the mockups' components board (3440 × 1800). Nothing in the shell loads it. Render it from a scratch copy of the shell tree (with `generated/` filled by `bin/cbox-shell-dev`) through an entry file in its root:

```qml
import QtQuick
import Quickshell
import qs
import qs.deco

ShellRoot {
    Window {
        visible: true; width: 3440; height: 1800; color: Theme.wall
        Board { id: board }
        Timer { interval: 1500; running: true; onTriggered: board.grabToImage(r => { r.saveToFile("/path/board.png"); Qt.quit(); }) }
    }
}
```

Run it with `QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software quickshell -p <copy>/entry.qml`, a scratch `XDG_STATE_HOME` whose `cbox-shell/settings.json` holds `{"theme": "sourcerer"}` for the second palette, and a `FONTCONFIG_FILE` that adds the font directory (see Fonts). Offscreen the tint blends over the board's faux windows but nothing is blurred: judge translucency in a headless Hyprland instance with the Lacquer block of `configs/hypr/hyprland.lua` loaded (the `cbox-quickshell-shell-preview` skill describes the test rig and how to give it the fonts), where the board renders through the real OpenGL scene graph and the curve renderer. The two renders matched except for text antialiasing.
