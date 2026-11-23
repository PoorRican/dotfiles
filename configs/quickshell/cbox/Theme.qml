pragma Singleton

import QtQuick
import Quickshell

// Look of the shell: palette, the Lacquer design tokens and the CRT tunables.
//
// Nothing here is edited by hand at run time. Colours come from the palette of
// the chosen theme (Palettes, rendered by nix/modules/cbox-shell.nix into
// generated/themes.json; bin/cbox-shell-dev fills generated/ when running from
// the worktree) and every tunable value comes from Settings, so a change made
// in the settings drop-down (or `Settings.set`) takes effect at once and is
// still there after a restart. Defaults live in Settings.qml.
//
// Lacquer is an art-deco coded look on dark translucent glass. deco/README.md
// is the grammar (what goes where); this file holds every number the grammar
// names, with the same names the mockups use for them (the CSS variables of
// /var/tmp/cbox-deco/r3-lacquer/src/lib.py): colour only from the eight palette
// colours plus transparency and mixes of them, two cut sizes, one line system,
// four type families, three glass elevations.
Singleton {
    id: root

    // ---- colours -------------------------------------------------------------

    // The theme being worn: Settings.theme, or the build default when that names
    // a palette this build does not have.
    readonly property string themeName: Palettes.has(Settings.theme) ? Settings.theme : Palettes.defaultTheme

    readonly property var palette: Palettes.colors(themeName)
    readonly property bool paletteLoaded: palette !== null

    // Deliberately garish stand-ins, shown only when generated/themes.json is
    // missing, so a half-built shell is obvious instead of subtly wrong.
    function pick(name: string, missing: string): color {
        return palette !== null && typeof palette[name] === "string" ? palette[name] : missing;
    }

    readonly property color bg: pick("bg", "black")
    readonly property color bgAlt: pick("bgAlt", "darkslategray")
    readonly property color edge: pick("edge", "gray")
    readonly property color fg: pick("fg", "white")
    readonly property color muted: pick("muted", "silver")
    readonly property color accent: pick("accent", "magenta")
    readonly property color accentDim: pick("accentDim", "purple")
    readonly property color urgent: pick("urgent", "red")

    // ---- derived colours -----------------------------------------------------
    // Every colour the look uses besides the eight above is a mix of them, of
    // black (depth only) or a transparency, so a new palette needs no new colours.

    readonly property color black: "#000000"

    // `a` at `amount` (0..1) over `b`, both opaque.
    function mix(a: color, amount: real, b: color): color {
        return Qt.rgba(a.r * amount + b.r * (1 - amount), a.g * amount + b.g * (1 - amount), a.b * amount + b.b * (1 - amount), 1);
    }

    // `c` at opacity `a`.
    function alpha(c: color, a: real): color {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // Secondary text, and the quiet text of captions and disabled things.
    readonly property color fg2: mix(fg, 0.68, muted)
    readonly property color mutedT: mix(muted, 0.60, fg2)
    // Accent and urgent as text: lifted towards fg so thin capitals stay readable.
    readonly property color accT: mix(accent, 0.76, fg)
    readonly property color urgT: mix(urgent, 0.56, fg)

    // The deepest plane: recessed fields, plates, the glass tint. And the desktop plane under glass.
    readonly property color ink: mix(bg, 0.52, black)
    readonly property color wall: mix(bg, 0.84, black)

    // The lit rim on a sheet's leading edge, and the quiet hairline of the bar's
    // lower edge and of drop-down sides.
    readonly property color lit: mix(fg, 0.58, edge)
    readonly property color rimQ: mix(fg, 0.30, edge)

    // The colour of a sheet's own shadow, and the far stop of the window border gradient.
    readonly property color shadow: mix(bg, 0.30, black)
    readonly property color gradEnd: mix(accentDim, 0.40, edge)

    // Tints of the accent, urgent and fg colours for hover fills and sheen.
    readonly property color acc10: alpha(accent, 0.10)
    readonly property color acc16: alpha(accent, 0.16)
    readonly property color acc28: alpha(accent, 0.28)
    readonly property color urg14: alpha(urgent, 0.14)
    readonly property color sheen: alpha(fg, 0.05)

    // ---- type ------------------------------------------------------------------

    // Four families, one job each. The first three come from Home Manager
    // (nix/modules/cbox-shell.nix), the last from hyprland-desktop.nix.
    //   display  Poiret One: the clock and large numerals only
    //   label    Josefin Sans: tracked capitals, labels, tabs, buttons
    //   text     Jost: reading text and values
    //   mono     JetBrainsMono Nerd Font: code, paths, icons
    readonly property string fontDisplay: "Poiret One"
    readonly property string fontLabel: "Josefin Sans"
    readonly property string fontText: "Jost"
    readonly property string fontMono: "JetBrainsMono Nerd Font"

    // Pixel sizes; the shell is drawn on a pixel grid. `fontFamily` and `fontSize`
    // are the mono 14 px of the pre-Lacquer look, which `RoleText`'s default
    // role `code` still is.
    readonly property string fontFamily: fontMono
    readonly property int fontSize: 14
    readonly property int pad: 8
    readonly property int border: 2
    readonly property int iconSize: 16

    // The type roles RoleText knows. Fields: family; size in px (Qt sizes fonts in
    // whole pixels, so the mockups' 11.5, 12.5, 13.5 and 17.5 are 12, 13, 14 and
    // 18, and 9.5 is 10); weight (CSS numbers; Josefin Sans and Jost are variable
    // fonts and Qt picks the named instance); letter spacing in em, added after
    // every glyph, the last one too; capitals; `line`, the line height as a
    // multiple of the size for text that wraps (0 = the font's own); `hinted`
    // for text that sits on the pixel grid (code and icons); `stroke`, px added
    // to the stems of Poiret One, whose hairlines are too thin at display sizes.
    readonly property var roles: ({
        // Poiret One: two roles, nothing else is ever set in it.
        display:      { family: fontDisplay, size: 38, weight: 400, spacing: 0.05,  caps: false, line: 0,    hinted: false, stroke: 0.45 },
        numeral:      { family: fontDisplay, size: 46, weight: 400, spacing: 0.14,  caps: false, line: 0,    hinted: false, stroke: 0.4 },
        // Josefin Sans, tracked capitals.
        heading:      { family: fontLabel,   size: 12,  weight: 600, spacing: 0.30,  caps: true,  line: 0,    hinted: false },
        tab:          { family: fontLabel,   size: 12,  weight: 600, spacing: 0.16,  caps: true,  line: 0,    hinted: false },
        buttonLarge:  { family: fontLabel,   size: 13,  weight: 600, spacing: 0.24,  caps: true,  line: 0,    hinted: false },
        button:       { family: fontLabel,   size: 12,  weight: 600, spacing: 0.22,  caps: true,  line: 0,    hinted: false },
        label:        { family: fontLabel,   size: 12,  weight: 600, spacing: 0.20,  caps: true,  line: 0,    hinted: false },
        caption:      { family: fontLabel,   size: 10,  weight: 600, spacing: 0.22,  caps: true,  line: 0,    hinted: false },
        // Jost, reading text and values.
        title:        { family: fontText,    size: 22,  weight: 500, spacing: 0.015, caps: false, line: 0,    hinted: false },
        subtitle:     { family: fontText,    size: 18,  weight: 500, spacing: 0.015, caps: false, line: 0,    hinted: false },
        body:         { family: fontText,    size: 18,  weight: 400, spacing: 0.012, caps: false, line: 1.6,  hinted: false },
        value:        { family: fontText,    size: 16,  weight: 500, spacing: 0.03,  caps: false, line: 0,    hinted: false },
        note:         { family: fontText,    size: 14,  weight: 400, spacing: 0.02,  caps: false, line: 1.45, hinted: false },
        // JetBrainsMono Nerd Font: code, paths, and the glyphs of icons.
        code:         { family: fontMono,    size: 14,  weight: 400, spacing: 0,     caps: false, line: 0,    hinted: true },
        icon:         { family: fontMono,    size: 16,  weight: 400, spacing: 0,     caps: false, line: 0,    hinted: true }
    })

    // ---- shapes and lines --------------------------------------------------------

    // One 45 degree cut at two sizes. `cut` is the corner of windows, panels,
    // drop-downs, popups and the switcher; `cutSmall` that of cards and inputs,
    // and, drawn as `stairSteps` stairs, of buttons, toggles, chips and cells.
    // A corner that touches the bar or a screen edge stays square.
    readonly property int cut: 16
    readonly property int cutSmall: 8
    readonly property int stairSteps: 2

    // The line system, measured inward from the edge of a shape in px:
    //   secondary  one line, `rim` wide, edge-coloured (lit on the leading edge of a sheet)
    //   primary    the rim, then the thick accent line `thickFrom`..`thickTo`, a gap, and
    //              the thin accentDim line `thinFrom`..`thinTo`: 2 px, 3 px, 1 px
    // The primary pair marks free-floating surfaces that take focus and nothing else.
    readonly property var line: ({ rim: 1, thickFrom: 1, thickTo: 3, thinFrom: 6, thinTo: 7 })
    // The same pair on a shape without a rim (the selected card): one px nearer the edge.
    readonly property var lineBare: ({ thickFrom: 0, thickTo: 2, thinFrom: 5, thinTo: 6 })

    // ---- glass -----------------------------------------------------------------
    // Every surface of the shell is dark translucent glass: the compositor blurs
    // what lies behind the surface (Hyprland layer rule `blur`, with `ignore_alpha`
    // = blurAlphaThreshold so that only the shape is blurred and the soft shadow
    // is not); the shell draws the tint, the lit rim and the shadow, never a blur.

    // Tint: `ink` at Settings.glass (0.78 in the design) for the bar, panel,
    // drop-downs and switcher, a touch more for popups. More opaque reads better
    // over light windows and shows less of what is behind. It never goes down to
    // blurAlphaThreshold: below that the compositor stops blurring the sheet.
    readonly property real glassAlpha: Settings.glass
    readonly property real glassPopupAlpha: Math.min(1, Settings.glass + 0.02)
    readonly property color glassSheet: alpha(ink, glassAlpha)
    readonly property color glassPopup: alpha(ink, glassPopupAlpha)
    // A sheet that covers the whole screen (the overview): denser, so small type
    // over a blurred desktop stays clean.
    readonly property color glassScrim: alpha(ink, Math.min(1, glassAlpha + 0.10))
    // The critical popup: the popup tint with an urgent wash.
    readonly property color glassCritical: Qt.tint(glassPopup, urg14)

    // The compositor's side of the recipe (decoration:blur is global in
    // Hyprland, so these are values to set there, not something QML applies).
    readonly property var glassBackdrop: ({ blur: 8, saturate: 1.35, brightness: 2.0, contrast: 1.4 })

    // Below this alpha a layer pixel is not blurred: above every shadow pixel
    // (shadowAlphaMax), below the tint.
    readonly property real blurAlphaThreshold: 0.6
    readonly property real shadowAlphaMax: 0.45

    // The shadow of an elevation (1 the bar, 2 the panel, drop-downs and switcher,
    // 3 popups): gaussian sigma in px, offset in px, opacity of the shadow colour
    // where the blurred copy is solid. GlassSheet draws it in a transparent
    // margin around the sheet.
    function elevation(level: int): var {
        switch (level) {
        case 1:
            return { blur: 16, dx: 0, dy: 10, opacity: 0.50 };
        case 3:
            return { blur: 24, dx: 0, dy: 12, opacity: 0.58 };
        default:
            return { blur: 34, dx: 10, dy: 16, opacity: 0.62 };
        }
    }

    // ---- window frame (what configs/hypr/hyprland.lua and windows/ must agree with) ----
    // The selected window's border runs accent, accentDim, gradEnd (three evenly
    // spaced stops, OkLab) at an angle that puts stop 1 at the corner nearest the
    // clock: top-left 30, top-right 150, bottom-right 210, bottom-left 330 degrees.
    // Other windows get a 1 px edge line and are dimmed to 66%.
    readonly property var windowBorderStops: [accent, accentDim, gradEnd]
    readonly property var windowBorderAngles: ({ tl: 30, tr: 150, br: 210, bl: 330 })
    readonly property real windowDim: 0.66

    // ---- bar and crown -----------------------------------------------------------
    // The bar is `barHeight` tall. The clock hangs from it on the crown: two
    // steps (half widths `outerHalf` then `innerHalf`, each `step` tall) so its
    // foot is `depth` below the bar, with the half-sun on the foot's centre; the
    // bar's items stop `gap` short of the crown. An open calendar extends the
    // inner step into a shaft `shaftWidth` wide.
    readonly property int barHeight: 44
    readonly property bool barVisible: Settings.barVisible
    readonly property var crown: ({ outerHalf: 230, innerHalf: 180, step: 8, depth: 16, sunRadius: 8, gap: 14, shaftWidth: 360 })
    // The gap between tiled windows and around them.
    readonly property int windowGap: 28

    // Side panel width in px (Settings.panelWidth).
    readonly property int panelWidth: Settings.panelWidth

    // ---- motion ------------------------------------------------------------------
    // Short and eased out; nothing bounces. Zero while the CRT look is on, which
    // moves in hard steps of its own.
    readonly property int durFast: crt ? 0 : 90
    readonly property int durBase: crt ? 0 : 160
    readonly property int durSlow: crt ? 0 : 280
    readonly property int easeOut: Easing.OutCubic
    readonly property int easeInOut: Easing.InOutCubic

    // ---- late-1990s CRT look ---------------------------------------------------
    // All of these are Settings keys. `qs ipc call panel crt false` flips the
    // master switch.

    // Master switch, and strength 0..1 of the visible effects (warm-up depth,
    // smear, scanlines, grille). Off or strength 0: no warm-up, no ghosting, no
    // grid, instant open/close.
    readonly property bool crt: Settings.crt && Settings.crtStrength > 0
    readonly property real crtStrength: Settings.crtStrength

    // Every motion is this many hard steps with no easing: warm-up, ghost
    // decay and the open/close slide.
    readonly property int crtSteps: Settings.crtSteps

    // Duration of one step in ms. Warm-up, ghost and slide each take
    // crtSteps * crtStepMs.
    readonly property int crtStepMs: Settings.crtStepMs

    // Warm-up: brightness/contrast of the first step, 0..1. 1 = no warm-up.
    // Each step moves towards 1 (full contrast); settled content is drawn
    // directly, without any shader, so text stays sharp.
    readonly property real crtWarmStart: 1 - (1 - Settings.crtWarmStart) * Settings.crtStrength

    // Ghosting: how fast the afterimage of closed or switched-away content
    // fades. Opacity per step is (1 - step / crtSteps) ^ crtGhostDecay.
    readonly property real crtGhostDecay: Settings.crtGhostDecay

    // Ghosting: horizontal smear in px reached on the last ghost step (0 = none).
    readonly property real crtGhostSmear: Settings.crtGhostSmear * Settings.crtStrength

    // Scanlines: darkness of one row per period, 0..1 (0 = off). Faint on purpose.
    readonly property real crtGrid: Settings.crtGrid * Settings.crtStrength

    // Aperture grille: darkness of one pixel column in three, 0..1 (0 = off).
    readonly property real crtGrille: Settings.crtGrille * Settings.crtStrength

    // Scanline period in px.
    readonly property int crtGridPitch: Settings.crtGridPitch
}
