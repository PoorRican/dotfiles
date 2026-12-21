pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "wallpaper/art.mjs" as WallpaperArt

// The user's settings: explicit defaults, persisted as JSON.
//
// File: $XDG_STATE_HOME/cbox-shell/settings.json (~/.local/state when unset). It
// holds only the keys that differ from their default, so a default that moves
// (the theme follows `my.desktop.theme` until the user picks one) still reaches
// everyone who did not choose. A missing, empty or malformed file means "all
// defaults"; a malformed one is copied to settings.json.bad before the next
// write replaces it. Out-of-range numbers are clamped, wrong types and unknown
// keys are ignored with a warning.
//
// A change takes effect at once (every consumer binds to the property) and is
// written 200 ms later. Read `Settings.crt`; write with `Settings.set("crt",
// false)`, which validates, or by plain assignment (`Settings.crt = false`),
// which persists as well but skips the validation.
//
// To add a key: one `property` line below (its initial value is the default)
// and one line in `schema`. Theme.qml is where visual keys are consumed.
Singleton {
    id: root

    // ---- keys ----------------------------------------------------------------

    // Name of a palette in generated/themes.json (Palettes.names). Recolours this
    // shell only, not Hyprland, rofi or Ghostty.
    property string theme: Palettes.defaultTheme

    // Opacity of the glass tint, 0.65..1 (Theme.glassAlpha). 1 is opaque lacquer.
    property real glass: 0.85

    // The CRT look (Theme.qml and crt/CrtSurface.qml say what each one does); off
    // by default since the Lacquer look, which moves with eased motion instead.
    property bool crt: false
    // 0..1: scales warm-up depth, ghost smear, scanlines and aperture grille.
    property real crtStrength: 1
    property int crtSteps: 4
    property int crtStepMs: 60
    property real crtWarmStart: 0.3
    property real crtGhostDecay: 1.5
    property real crtGhostSmear: 3
    property real crtGrid: 0.08
    property real crtGrille: 0.05
    property int crtGridPitch: 3

    // Side panel width in px.
    property int panelWidth: 560

    // The top bar is drawn.
    property bool barVisible: true

    // Night light (display section): on/off, and the colour temperature in K.
    property bool nightLight: false
    property int nightLightTemp: 4000

    // The agent tabs chosen in the settings: [{ id, label, cwd, approvals, adapter }],
    // or null for the profiles of config.json (Config.profiles reads it).
    property var agentProfiles: null

    // Notifications (notifications/NotificationCenter.qml): do-not-disturb; how many seconds a popup stays when
    // the sender sets no timeout (normal and low urgency; critical stays until closed); the application names
    // whose popups are dropped, and every application name seen (what the settings offer to mute).
    property bool notifyDnd: false
    property int notifyTimeout: 8
    property int notifyTimeoutLow: 5
    property var notifyMuted: []
    property var notifySeen: []

    // Applications pinned to the overview's app rail: desktop id stems.
    property var overviewPins: ["obsidian", "jetbrains-pycharm", "vivaldi-stable"]
    // Scratchpads (Hyprland special workspaces) the overview lists; "magic" is always listed.
    property var scratchpads: ["magic"]

    // Desktop wallpaper (wallpaper/art.mjs): a design name, or "none" for no wallpaper layer at all.
    property string wallpaper: "circuit"

    // Window decorations the shell draws over Hyprland's own border (frames/):
    // corner accents on the selected window, the name plate on terminal windows,
    // and cut corners. All three off: no overlay at all.
    property bool frameAccents: true
    property bool framePlates: true
    property bool frameCuts: true

    // Keep awake (wake/Wake.qml): the length in minutes of the session a right click on
    // the bar's pill starts, the last one picked; 0 is no time limit.
    property int wakeMinutes: 60

    // Validation of every key: kind bool | int | real | choice | list, min and max for
    // numbers (clamped), `choices` for a choice, any array (or null) for a list. Every key above needs a line here.
    readonly property var schema: ({
        theme: { kind: "choice", choices: () => Palettes.names },
        glass: { kind: "real", min: 0.65, max: 1 },
        crt: { kind: "bool" },
        crtStrength: { kind: "real", min: 0, max: 1 },
        crtSteps: { kind: "int", min: 1, max: 12 },
        crtStepMs: { kind: "int", min: 10, max: 300 },
        crtWarmStart: { kind: "real", min: 0, max: 1 },
        crtGhostDecay: { kind: "real", min: 0.1, max: 6 },
        crtGhostSmear: { kind: "real", min: 0, max: 12 },
        crtGrid: { kind: "real", min: 0, max: 1 },
        crtGrille: { kind: "real", min: 0, max: 1 },
        crtGridPitch: { kind: "int", min: 2, max: 8 },
        panelWidth: { kind: "int", min: 360, max: 1200 },
        barVisible: { kind: "bool" },
        nightLight: { kind: "bool" },
        nightLightTemp: { kind: "int", min: 1000, max: 20000 },
        agentProfiles: { kind: "list" },
        notifyDnd: { kind: "bool" },
        notifyTimeout: { kind: "int", min: 1, max: 60 },
        notifyTimeoutLow: { kind: "int", min: 1, max: 60 },
        notifyMuted: { kind: "list" },
        notifySeen: { kind: "list" },
        overviewPins: { kind: "list" },
        scratchpads: { kind: "list" },
        wallpaper: { kind: "choice", choices: () => WallpaperArt.CHOICES },
        frameAccents: { kind: "bool" },
        framePlates: { kind: "bool" },
        frameCuts: { kind: "bool" },
        wakeMinutes: { kind: "int", min: 0, max: 1440 }
    })

    // ---- file ----------------------------------------------------------------

    readonly property string stateHome: {
        const xdg = Quickshell.env("XDG_STATE_HOME") || "";
        return xdg.startsWith("/") ? xdg : (Quickshell.env("HOME") || "") + "/.local/state";
    }
    readonly property string dir: stateHome + "/cbox-shell"
    readonly property string path: dir + "/settings.json"

    // Why the file was not used at startup ("" when it was fine or missing).
    property string loadError: ""

    // The file was written.
    signal saved
    signal saveFailed(string reason)

    property var _defaults: ({})
    // Text of a malformed file, to keep in settings.json.bad on the next write.
    property string _badText: ""

    FileView {
        id: file
        path: root.path
        blockLoading: true
        printErrors: false
        atomicWrites: true

        onSaved: root.saved()
        onSaveFailed: error => {
            console.error("cbox Settings: cannot write " + root.path + " (" + error + ")");
            root.saveFailed(String(error));
        }
    }

    FileView {
        id: badFile
        path: root.path + ".bad"
        printErrors: false
    }

    Timer {
        id: saveTimer
        interval: 200
        onTriggered: root.save()
    }

    // ---- API -----------------------------------------------------------------

    // { ok, value }: `value` made valid for `key` (numbers clamped, ints rounded),
    // or ok = false for an unknown key or a value of the wrong type.
    function coerce(key: string, value: var): var {
        const refused = { ok: false, value: undefined };
        const spec = schema[key];
        if (spec === undefined)
            return refused;
        if (spec.kind === "bool")
            return typeof value === "boolean" ? { ok: true, value: value } : refused;
        if (spec.kind === "list")
            return value === null || Array.isArray(value) ? { ok: true, value: value } : refused;
        if (spec.kind === "choice")
            return typeof value === "string" && spec.choices().indexOf(value) >= 0 ? { ok: true, value: value } : refused;
        if (typeof value !== "number" || !isFinite(value))
            return refused;
        const clamped = Math.min(spec.max, Math.max(spec.min, value));
        return { ok: true, value: spec.kind === "int" ? Math.round(clamped) : clamped };
    }

    // Validated write of one key. Returns false, and changes nothing, when the
    // key is unknown or the value has the wrong type.
    function set(key: string, value: var): bool {
        const result = coerce(key, value);
        if (!result.ok) {
            console.warn("cbox Settings: refused " + key + " = " + JSON.stringify(value));
            return false;
        }
        root[key] = result.value;
        return true;
    }

    function defaultOf(key: string): var {
        return _defaults[key];
    }

    function reset(key: string): void {
        if (_defaults.hasOwnProperty(key))
            root[key] = _defaults[key];
    }

    // The keys that differ from their default: what the file holds.
    function overrides(): var {
        const out = {};
        for (const key of Object.keys(schema)) {
            if (root[key] !== _defaults[key])
                out[key] = root[key];
        }
        return out;
    }

    function save(): void {
        saveTimer.stop();
        if (_badText !== "") {
            badFile.setText(_badText);
            _badText = "";
        }
        file.setText(JSON.stringify(overrides(), null, 2) + "\n");
    }

    function _fail(reason: string, raw: string): void {
        loadError = reason;
        _badText = raw;
        console.warn("cbox Settings: " + path + " " + reason + "; using the defaults");
    }

    function _load(): void {
        const raw = file.text();
        loadError = "";
        if (raw.trim() === "")
            return;
        let parsed = null;
        try {
            parsed = JSON.parse(raw);
        } catch (e) {
            _fail("is not valid JSON (" + e.message + ")", raw);
            return;
        }
        if (parsed === null || typeof parsed !== "object" || Array.isArray(parsed)) {
            _fail("is not a JSON object", raw);
            return;
        }
        for (const key of Object.keys(parsed)) {
            if (schema[key] === undefined) {
                console.warn("cbox Settings: ignored unknown key '" + key + "' in " + path);
                continue;
            }
            const result = coerce(key, parsed[key]);
            if (!result.ok) {
                console.warn("cbox Settings: ignored " + key + " = " + JSON.stringify(parsed[key]) + " in " + path + " (wrong type or unknown choice)");
                continue;
            }
            root[key] = result.value;
        }
    }

    Component.onCompleted: {
        const keys = Object.keys(schema);
        const defaults = {};
        for (const key of keys)
            defaults[key] = root[key];
        _defaults = defaults;
        _load();
        // From here on a change of any key, by set() or by assignment, is saved.
        for (const key of keys)
            root[key + "Changed"].connect(() => saveTimer.restart());
    }
}
