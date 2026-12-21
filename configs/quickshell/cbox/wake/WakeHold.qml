pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs

// What keeps the desktop awake while a session runs (Wake.qml), and the `wake` IPC
// target. shell.qml makes one.
//
// It is a Wayland idle inhibitor: Hyprland counts it while its surface is mapped, and
// hypridle then neither locks nor turns the display off (configs/hypr/hypridle.conf
// obeys Wayland inhibitors; it ignores systemd's, which agent jobs hold). Its surface
// is a transparent 1 x 1 layer surface that takes no input, namespace `cbox-wake`:
//   - always mapped; only the inhibitor follows the session. Hyprland weighs an
//     inhibitor when it is made and on window focus, map and fullscreen changes, but
//     not when a layer maps, so an inhibitor made together with its surface would not
//     count until the next focus change. A surface made anew (its screen came back)
//     waits a second before it takes the inhibitor.
//   - on the Background layer: Hyprland hides Top layers under a fullscreen window (a
//     hidden surface's inhibitor does not count), and an Overlay surface would keep a
//     fullscreen window from direct scanout.
//
// IPC (`quickshell ipc -c cbox call wake <function>`); each returns `status` after it:
//   start <minutes>   a session of that many minutes, 0 for no time limit, in place of
//                     the one that runs; a negative number changes nothing
//   extend <minutes>  the running session ends that much later (not one without an end)
//   stop, toggle      toggle starts the last duration picked (Settings.wakeMinutes)
//   status            "off", "on, no time limit" or "on until 18:42, 41:59 left"
Scope {
    id: root

    // The bar's screen; Qt can report a nameless placeholder when the last output goes.
    readonly property var screen: Desktop.screen !== null && Desktop.screen.name !== "" ? Desktop.screen : null

    Variants {
        model: root.screen !== null ? [root.screen] : []

        PanelWindow {
            id: holder

            required property var modelData

            property bool settled: false

            screen: modelData
            anchors {
                top: true
                left: true
            }
            implicitWidth: 1
            implicitHeight: 1
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}

            WlrLayershell.namespace: "cbox-wake"
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // Mapped by then: the inhibitor is made on a surface Hyprland shows.
            Timer {
                interval: 1000
                running: true
                onTriggered: holder.settled = true
            }

            IdleInhibitor {
                window: holder
                enabled: Wake.active && holder.settled
            }
        }
    }

    IpcHandler {
        target: "wake"

        function start(minutes: int): string {
            if (minutes >= 0)
                Wake.start(minutes);
            return status();
        }

        function extend(minutes: int): string {
            Wake.extend(minutes);
            return status();
        }

        function stop(): string {
            Wake.stop();
            return status();
        }

        function toggle(): string {
            Wake.toggle();
            return status();
        }

        function status(): string {
            if (!Wake.active)
                return "off";
            return Wake.timed ? "on until " + Wake.endText + ", " + Wake.left + " left" : "on, no time limit";
        }
    }
}
