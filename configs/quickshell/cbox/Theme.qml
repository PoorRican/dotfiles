pragma Singleton

import QtQuick
import Quickshell

// Look of the shell: palette, type metrics and the CRT tunables.
//
// Nothing here is edited by hand at run time. Colours come from the palette of
// the chosen theme (Palettes, rendered by nix/modules/cbox-shell.nix into
// generated/themes.json; bin/cbox-shell-dev fills generated/ when running from
// the worktree) and every tunable value comes from Settings, so a change made
// in the settings drop-down (or `Settings.set`) takes effect at once and is
// still there after a restart. Defaults live in Settings.qml.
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

    // ---- type and layout -----------------------------------------------------

    // Pixel sizes; the shell is drawn on a pixel grid.
    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 14
    readonly property int pad: 8
    readonly property int border: 2

    // Side panel width in px (Settings.panelWidth).
    readonly property int panelWidth: Settings.panelWidth

    // Top bar: its height in px, as tall as Waybar's, and whether it is drawn.
    readonly property int barHeight: 33
    readonly property bool barVisible: Settings.barVisible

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
