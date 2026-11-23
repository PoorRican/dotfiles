pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs
import "focusborder.mjs" as Rules

// Turns the selected window's border gradient towards the clock.
//
// Hyprland draws the border of the selected window itself (the Lacquer block of configs/hypr/hyprland.lua: 2 px,
// three stops, accent first). A gradient has one angle, and the angle decides which corner of the window carries the
// bright end, so whenever the selected window or its place changes this picks the window's corner nearest the clock
// (top centre of its monitor) and sets the angle that puts stop 1 there (Rules.ANGLES). One call to the compositor
// per change that matters: none when the angle, the stops and the edge colour are what was sent last.
//
// The call is Lua, set with hl.config through Hyprland.dispatch (Rules.dispatchLua explains why that works); a
// compositor that does not run a Lua config is left alone. Nothing here polls: Hyprland's events say when the
// window, its floating mode, its fullscreen state, its workspace or the layout changed, and the window's geometry is
// read once after the event and once more after the layout has stopped animating (windows slide into place for about
// half a second, and the first answer holds the place from the middle of that).
//
// Not covered: a floating window dragged or resized with the pointer, or a tiled split moved with a bind, sends no
// event, so the angle follows at the next one (focus change, any window opening or closing). The corner only changes
// when the window's middle crosses the monitor's, so the border is right again as soon as the drag has been dropped
// and anything else happens.
//
// Started by shell.qml with FocusBorder.start(); a Quickshell singleton is created when first used.
Singleton {
    id: root

    // The clock's height on its monitor in px (the middle of the bar).
    readonly property real clockY: Theme.barHeight / 2

    // Turn off to leave the angle where it is (nothing is sent).
    property bool enabled: true

    // The stops and the inactive colour the shell's theme says, "rrggbb". They follow a theme change at run time.
    readonly property var stops: Theme.windowBorderStops.map(c => Rules.hex(c))
    readonly property string edge: Rules.hex(Theme.edge)

    // The last angle sent, 0 before the first send. The dispatch text itself is what is compared.
    property int angle: 0
    property string _sent: ""

    function start(): void {
        schedule();
    }

    // A theme change moves the palette's colours one at a time (each of Theme's colours is its own binding), so these wait
    // for the pass below instead of sending a half-changed gradient.
    onStopsChanged: schedule(false)
    onEdgeChanged: schedule(false)
    onEnabledChanged: schedule(false)

    // Events after which the selected window or its place may be another one. `animates` ones move windows, so the
    // geometry is read again once they have settled.
    readonly property var triggers: ({
        activewindowv2: false,
        focusedmonv2: false,
        activespecialv2: false,
        workspacev2: true,
        openwindow: true,
        closewindow: true,
        movewindowv2: true,
        changefloatingmode: true,
        fullscreen: true,
        togglegroup: true,
        moveintogroup: true,
        moveoutofgroup: true,
        pin: true,
        monitoraddedv2: true,
        monitorremoved: true,
        configreloaded: true
    })

    Connections {
        target: Hyprland

        function onRawEvent(event): void {
            const animates = root.triggers[event.name];
            if (animates === undefined)
                return;
            // A reload resets the gradient to the config's: send again.
            if (event.name === "configreloaded")
                root._sent = "";
            root.schedule(animates);
        }
    }

    // The window's place as of the last answer: evaluate when the compositor's answer to refresh() has landed.
    Connections {
        target: Hyprland.activeToplevel

        function onLastIpcObjectChanged(): void {
            root.evaluate();
        }
    }

    // ---- the work ---------------------------------------------------------------------

    property bool _settle: false
    property int _step: 0

    // Asks for the window's geometry after `settle` (or not) a second look. Events that arrive together are one pass.
    function schedule(settle: bool): void {
        _settle = settle === true;
        _step = 0;
        pass.interval = 30;
        pass.restart();
    }

    Timer {
        id: pass

        repeat: false

        onTriggered: {
            switch (root._step) {
            case 0:
                // The window's geometry, from the compositor, then a short wait for the answer.
                Hyprland.refreshToplevels();
                root._step = 1;
                interval = 80;
                restart();
                break;
            case 1:
                root.evaluate();
                if (root._settle) {
                    root._step = 2;
                    interval = 650;
                    restart();
                }
                break;
            case 2:
                Hyprland.refreshToplevels();
                root._step = 3;
                interval = 80;
                restart();
                break;
            default:
                root.evaluate();
            }
        }
    }

    // Sends the angle for the selected window when it is not the one sent last.
    function evaluate(): void {
        if (!enabled || !Hyprland.usingLua)
            return;
        const top = Hyprland.activeToplevel;
        if (top === null || top === undefined)
            return;
        const monitor = top.monitor !== null && top.monitor !== undefined ? top.monitor : Hyprland.focusedMonitor;
        const angle = Rules.chooseAngle(top.lastIpcObject, monitor, clockY);
        if (angle === null)
            return;
        const lua = Rules.dispatchLua(stops, edge, angle);
        if (lua === _sent)
            return;
        _sent = lua;
        root.angle = angle;
        Hyprland.dispatch(lua);
    }
}
