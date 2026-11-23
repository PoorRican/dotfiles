import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import "art.mjs" as Art

// The desktop wallpaper: one surface per screen on the bottom-most layer (Background), under every
// window, covering the whole screen including the strip the bar occupies. It takes no keyboard and
// no pointer, reserves no space, and is static: the picture is drawn once per size or palette
// change (WallpaperArt) and then only composited.
//
// Settings.wallpaper names the design (Art.NAMES); "none" creates no surface at all, so Hyprland
// shows its own background. The colours are the shell's palette (Theme), so a theme change redraws.
Variants {
    model: Settings.wallpaper === "none" || !Theme.paletteLoaded ? [] : Quickshell.screens

    PanelWindow {
        id: win

        required property var modelData

        screen: modelData
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        // Ignore the bar's exclusive zone, so the picture runs under it; claim none of our own.
        exclusionMode: ExclusionMode.Ignore
        // The ground colour, so the screen is never transparent while the raster is made.
        color: Art.ground(Theme.palette)
        // An empty input region: every pointer event goes through.
        mask: Region {}

        WlrLayershell.namespace: "cbox-wallpaper"
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        WallpaperArt {
            anchors.fill: parent
            name: Settings.wallpaper
            colors: Theme.palette
            pixelRatio: win.screen !== null ? win.screen.devicePixelRatio : 1
        }
    }
}
