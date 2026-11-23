import QtQuick
import Quickshell
import qs

// The overlay that draws over the windows what Hyprland cannot draw (frames/frames.mjs says what and why): the corner accents of the
// selected window, the name plate of terminal windows, and the cut corners of every window. One layer per screen, above the
// windows and below every other surface of the shell. While all three are off (Settings.frameAccents, framePlates, frameCuts)
// nothing is read or drawn and each layer is a 1 x 1 surface, which is still mapped: it keeps its place under the bar.
//
//   FrameTracker.qml   where the windows are, from Hyprland's events; which of them are still moving
//   FrameLayer.qml     the layer of one screen and what it draws
//   WindowFrame.qml    one window: its corners and its plate
//   CornerFrame.qml    one corner: wedge, frame line, accent
//   NamePlate.qml      the plate
//
// Create it right after the wallpaper, before the bar and the panels: surfaces of one layer stack in the order they were created,
// and the overlay belongs under all of them.
Scope {
    id: root

    readonly property bool enabled: Settings.frameAccents || Settings.framePlates || Settings.frameCuts

    FrameTracker {
        id: frameTracker

        enabled: root.enabled
    }

    Variants {
        model: Quickshell.screens

        FrameLayer {
            tracker: frameTracker
            active: root.enabled
        }
    }
}
