import QtQuick
import Quickshell
import qs
import qs.bar.items
import qs.dropdown
import qs.frames
import qs.notifications
import qs.overview
import qs.panel
import qs.switcher
import qs.wake
import qs.wallpaper
import qs.windows

// cbox desktop shell: the top bar with its drop-down panels, and the left side
// panel. `quickshell -c cbox`; see nix/modules/cbox-shell.nix and bin/cbox-shell-dev.
//
//   bar/items/BarLayout.qml    the bar and the list of its items
//   dropdown/                  the framework a bar item opens its panel with
//   settings/                  the settings drop-down and its sections
//   panel/                     the side panel (agents, notes)
//   media/, notifications/     now playing; the notification daemon, popups and drawer
//   windows/, switcher/, overview/   the window model; Super+Tab; workspaces, app rail, scratchpads
//   wallpaper/                 the desktop background, drawn from the palette
//   wake/                      keep awake: the session the bar's pill starts, and its idle inhibitor
//
// IPC targets (`quickshell ipc -c cbox call <target> <function>`): panel, bar,
// dropdown, wake.
ShellRoot {
    // The selected window's border gradient turns toward the clock (windows/FocusBorder.qml).
    Component.onCompleted: FocusBorder.start()

    Wallpaper {}

    // Right after the wallpaper: layer surfaces stack in creation order, and the
    // window decorations belong under every other shell surface of their layer.
    Frames {}

    Panel {
        id: sidePanel

        // The bar's agent indicators open it through QML (Desktop.openAgentTab).
        Component.onCompleted: Desktop.sidePanel = sidePanel
    }

    BarLayout {}

    // Creating the popups creates the notification daemon.
    NotificationPopups {}

    Switcher {}

    Overview {}

    DropDownIpc {}

    // Keep awake: the idle inhibitor of a session and the `wake` IPC target.
    WakeHold {}
}
