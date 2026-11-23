import QtQuick
import Quickshell.Hyprland
import qs

// Where the drop-downs live: an item that fills the bar's window, which every
// DropDown makes its parent (DropDowns.layer). Bar.qml puts it above the bar's
// glass and items. It draws nothing and takes no pointer events itself; each
// open drop-down answers for its own sheet.
//
// It also holds the outside-click dismissal, through hyprland_focus_grab_v1:
// `cleared` fires when anything outside the grabbed window is clicked or touched.
// The grab is the bar's window, whose input region (Bar.qml `mask`) is the bar,
// the crown and the open sheet, so a click on a window, the wallpaper or a shadow
// is outside and a click on the bar's own items is not (they stay clickable).
Item {
    id: root

    Component.onCompleted: DropDowns.layer = root
    Component.onDestruction: {
        if (DropDowns.layer === root)
            DropDowns.layer = null;
    }

    HyprlandFocusGrab {
        windows: BarState.window !== null ? [BarState.window] : []
        active: DropDowns.current !== ""

        onCleared: DropDowns.close()
    }
}
