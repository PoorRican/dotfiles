import QtQuick
import qs
import qs.settings

// The look of the shell: colour theme, the CRT effect, the side panel's width.
// Every row writes to Settings, so a change shows at once and is kept.
SettingsSection {
    title: "look"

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
        text: "Recolours this shell only. Waybar, Hyprland, Ghostty and the other apps follow my.desktop.theme in the Nix configuration."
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
