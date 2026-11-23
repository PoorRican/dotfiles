import QtQuick
import qs
import qs.settings

// The look of the shell: colour theme, the CRT effect, the side panel's width.
// Every row writes to Settings, so a change shows at once and is kept.
SettingsSection {
    title: "look"

    // The page is 527 px wide whatever it holds (the drop-down is 720 px with the
    // section list), so that no long note or row can widen the drop-down.
    implicitWidth: 527

    ChoiceRow {
        label: "theme"
        value: Theme.themeName
        options: Palettes.names.map(name => ({
            value: name,
            label: name,
            swatch: [Palettes.themes[name].bg, Palettes.themes[name].fg, Palettes.themes[name].accent]
        }))
        onPicked: value => Settings.set("theme", value)
    }

    SettingNote {
        text: "Recolours this shell only. Hyprland, rofi, Ghostty and the other apps follow my.desktop.theme in the Nix configuration."
    }

    ChoiceRow {
        label: "wallpaper"
        value: Settings.wallpaper
        options: Settings.schema.wallpaper.choices().map(name => ({ value: name, label: name }))
        onPicked: value => Settings.set("wallpaper", value)
    }

    SliderRow {
        label: "glass opacity"
        value: Settings.glass
        min: 0.65
        max: 1
        step: 0.01
        valueText: Math.round(100 * Settings.glass) + "%"
        onMoved: value => Settings.set("glass", value)
    }

    SettingNote {
        text: "How dark the glass is. Raise it if text is hard to read over a bright window."
    }

    ToggleRow {
        label: "window corner accents"
        value: Settings.frameAccents
        onToggled: value => Settings.set("frameAccents", value)
    }

    ToggleRow {
        label: "terminal name plates"
        value: Settings.framePlates
        onToggled: value => Settings.set("framePlates", value)
    }

    ToggleRow {
        label: "cut window corners"
        value: Settings.frameCuts
        onToggled: value => Settings.set("frameCuts", value)
    }

    ToggleRow {
        label: "crt effect"
        value: Settings.crt
        onToggled: value => Settings.set("crt", value)
    }

    SliderRow {
        label: "crt strength"
        value: Settings.crtStrength
        min: 0
        max: 1
        step: 0.1
        live: Settings.crt
        onMoved: value => Settings.set("crtStrength", value)
    }

    StepperRow {
        label: "panel width"
        value: Settings.panelWidth
        min: 360
        max: 1200
        step: 20
        unit: "px"
        onMoved: value => Settings.set("panelWidth", value)
    }
}
