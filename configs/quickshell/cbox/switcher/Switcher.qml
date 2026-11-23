pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.crt
import qs.dropdown
import qs.windows

// The window switcher: one sheet of glass over the windows holding a row of
// notched cards, most recently used first, each with the window's snapshot, its
// application's name and its title (switcher/SwitcherView.qml).
//
// Hold Super and press Tab to step forward (Shift+Tab steps back); releasing
// Super goes to the highlighted window; Esc cancels. The first step already
// highlights the previous window, so Super+Tab with a quick release toggles
// between the last two windows. The row appears after a short delay while Super
// is held; a flick that ends sooner never shows it.
//
// Keys. Hyprland binds Super+Tab and Super+Shift+Tab (configs/hypr/hyprland.lua)
// and calls the IPC functions `next` and `prev`: Super is part of those chords,
// so Hyprland takes them before any surface sees them. Two things end the hold:
//   - hyprland.lua watches the Super key while a switcher chord is held and
//     calls `release` when it comes up. It sees the release whatever has the
//     keyboard, so a quick flick that ends before this window has focus (the
//     IPC call and the layer surface take about 60-100 ms) still switches.
//   - this window has exclusive keyboard focus and sees the release too (the
//     compositor sends a key's release to whoever has focus then, whoever got
//     the press); that covers a hyprland.lua without the watcher.
// Both call release(), which does nothing unless a hold is on, so one release
// seen twice is harmless. A key that reaches this window without Super held (the
// release was missed) ends the hold without switching: the switcher stays open
// and is driven by Tab, the arrow keys, Enter, Esc and the mouse. Super+Esc is a
// Hyprland bind that calls `close`, because an Esc that comes before this window
// has the keyboard would go to the focused window.
//
// IPC (`quickshell ipc -c cbox call switcher <function>`): open, close, toggle,
// next, prev, release, commit, status. Not `show`: the CLI parses
// `ipc call switcher show` as the `ipc show` subcommand.
Scope {
    id: root

    // A switch is under way: `order` is frozen, a card is highlighted, and the
    // release or Enter goes to it.
    property bool open: false

    // The switcher is on screen. A hold (Super+Tab) shows nothing for the first
    // `revealDelayMs`: a quick flick that ends before then switches without a
    // surface ever existing, so it neither flashes the overlay nor has to wait out
    // the exclusive keyboard focus the surface takes. Opened by IPC `open` it shows
    // at once.
    property bool revealed: false
    readonly property int revealDelayMs: 150

    // Opened by `next` or `prev`: Super is held, and its release switches.
    property bool hold: false

    // The highlighted card, an index into `order`.
    property int index: 0

    // The windows as they were when the switcher opened, most recently used
    // first. It does not move while the switcher is up.
    property var order: []

    // The first card on show when the row is wider than the screen.
    property int first: 0

    readonly property int count: order.length
    readonly property var current: index >= 0 && index < order.length ? order[index] : null

    // A window that closes while the switcher is up leaves it.
    Connections {
        target: Windows

        function onWindowsChanged(): void {
            const live = Windows.windows;
            const kept = root.order.filter(w => live.indexOf(w) >= 0);
            if (kept.length === root.order.length)
                return;
            root.order = kept;
            if (kept.length === 0)
                root.close();
            root.index = Math.max(0, Math.min(root.index, kept.length - 1));
            root._scroll();
        }
    }

    Component.onCompleted: Windows.start()

    // Card size and spacing, in px: the style board's switcher (r2 components
    // board, section 05). The sheet holds them with `sheetPad` around, and keeps
    // `screenMargin` clear of the screen's edges.
    readonly property int cardWidth: 560
    readonly property int cardHeight: 392
    readonly property int cardGap: 40
    readonly property int sheetPad: 36
    readonly property int screenMargin: 64

    // How many cards fit across the screen.
    readonly property int visibleCards: {
        const screenWidth = Desktop.screen ? Desktop.screen.width : 1920;
        const room = screenWidth - 2 * (screenMargin + sheetPad);
        return Math.max(1, Math.min(count, Math.floor((room + cardGap) / (cardWidth + cardGap))));
    }

    // How far the sheet has come in, 0 to 1: it fades and rises a few pixels
    // over Theme.durBase when it shows, and fades out over Theme.durFast when it
    // goes. Nothing waits for it: the keys, the focus and the switch itself are
    // done by the time the sheet starts to fade. Zero-length while the CRT look
    // is on.
    property real presence: 0

    // The surface is mapped: the switcher is shown, or the sheet is still fading out.
    readonly property bool onScreen: revealed || presence > 0

    onRevealedChanged: {
        if (revealed) {
            fadeOut.stop();
            fadeIn.restart();
        } else {
            fadeIn.stop();
            fadeOut.restart();
        }
    }

    NumberAnimation {
        id: fadeIn

        target: root
        property: "presence"
        from: 0
        to: 1
        duration: Theme.durBase
        easing.type: Theme.easeOut
    }

    NumberAnimation {
        id: fadeOut

        target: root
        property: "presence"
        to: 0
        duration: Theme.durFast
        easing.type: Theme.easeOut
    }

    // Time of a release that found the switcher closed (see release()), and of
    // the last close.
    property real _earlyReleaseAt: 0
    property real _closedAt: 0

    // ---- state changes ------------------------------------------------------------------

    function _scroll(): void {
        if (index < first)
            first = index;
        else if (index >= first + visibleCards)
            first = index - visibleCards + 1;
        first = Math.max(0, Math.min(first, count - visibleCards));
    }

    // Opens on the card `start` (negative counts from the end). False when there is
    // no window to show.
    function _begin(start: int, holdMode: bool): bool {
        const list = Windows.windows.slice();
        if (list.length === 0)
            return false;
        DropDowns.close();
        Windows.refresh();
        order = list;
        index = Math.max(0, Math.min(start < 0 ? list.length + start : start, list.length - 1));
        hold = holdMode;
        first = 0;
        _scroll();
        open = true;
        if (holdMode)
            revealer.restart();
        else
            _reveal();
        return true;
    }

    function _reveal(): void {
        if (!open)
            return;
        revealed = true;
        Qt.callLater(focusKeys);
    }

    Timer {
        id: revealer

        interval: root.revealDelayMs
        onTriggered: root._reveal()
    }

    function focusKeys(): void {
        if (revealed)
            keys.forceActiveFocus();
    }

    // One card forward or back, wrapping.
    function step(delta: int): void {
        if (count === 0)
            return;
        index = ((index + delta) % count + count) % count;
        _scroll();
    }

    // Super+Tab (dir 1) or Super+Shift+Tab (dir -1): steps, opening first if need be.
    function advance(dir: int): void {
        if (open) {
            step(dir);
            return;
        }
        // Super was already released: the `release` call overtook this one.
        if (Date.now() - _earlyReleaseAt < 300) {
            _earlyReleaseAt = 0;
            const list = Windows.windows;
            if (list.length >= 2)
                Windows.goTo(list[dir > 0 ? 1 : list.length - 1]);
            return;
        }
        // A hold needs a window to switch to.
        if (Windows.windows.length < 2)
            return;
        _begin(dir > 0 ? 1 : -1, true);
    }

    // Super came up. Switches when the switcher was opened by a hold.
    function release(): void {
        if (!open) {
            if (Date.now() - _closedAt > 250)
                _earlyReleaseAt = Date.now();
            return;
        }
        if (hold)
            commit();
    }

    // Goes to the highlighted window and closes. This window still holds the
    // exclusive keyboard focus at the compositor for a frame after it closes, and
    // Hyprland refuses a focus command until that is gone, so goTo waits for it
    // (Windows.settleFocus).
    function commit(): void {
        if (!open)
            return;
        const target = current;
        close();
        if (target !== null)
            Windows.goTo(target);
    }

    function commitIndex(i: int): void {
        if (i >= 0 && i < count)
            index = i;
        commit();
    }

    // Closes without switching.
    function close(): void {
        if (open) {
            open = false;
            revealed = false;
            revealer.stop();
            hold = false;
            _closedAt = Date.now();
        }
    }

    // ---- keys ---------------------------------------------------------------------------

    // Keys reach the window through `keys` (below), which holds the focus.

    function _isSuper(key: int): bool {
        return key === Qt.Key_Super_L || key === Qt.Key_Super_R || key === Qt.Key_Meta;
    }

    function keyPressed(event: var): void {
        if (!open)
            return;
        event.accepted = true;
        if (_isSuper(event.key))
            return;
        // Super is not down although a hold is on: the release was missed.
        // Do not guess; keep the switcher open and let the keys drive it.
        if (hold && (event.modifiers & Qt.MetaModifier) === 0)
            hold = false;
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        switch (event.key) {
        case Qt.Key_Escape:
            close();
            break;
        case Qt.Key_Tab:
            step(shift ? -1 : 1);
            break;
        case Qt.Key_Backtab:
        case Qt.Key_Left:
        case Qt.Key_Up:
            step(-1);
            break;
        case Qt.Key_Right:
        case Qt.Key_Down:
            step(1);
            break;
        case Qt.Key_Home:
            index = 0;
            _scroll();
            break;
        case Qt.Key_End:
            index = Math.max(0, count - 1);
            _scroll();
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            commit();
            break;
        default:
            event.accepted = false;
        }
    }

    function keyReleased(event: var): void {
        if (open && !event.isAutoRepeat && _isSuper(event.key)) {
            event.accepted = true;
            release();
        }
    }

    // ---- IPC ------------------------------------------------------------------------------

    IpcHandler {
        target: "switcher"

        // Opens it, highlighting the previous window. Closed by Enter, Esc or a click;
        // releasing Super does nothing.
        function open(): void {
            if (!root.open)
                root._begin(1, false);
        }

        function close(): void {
            root.close();
        }

        function toggle(): void {
            if (root.open)
                root.close();
            else
                root._begin(1, false);
        }

        // Super+Tab: opens (highlighting the previous window) or steps forward.
        function next(): void {
            root.advance(1);
        }

        // Super+Shift+Tab: opens (highlighting the oldest window) or steps back.
        function prev(): void {
            root.advance(-1);
        }

        // Super came up: switches to the highlighted window if the switcher was opened by next or prev.
        function release(): void {
            root.release();
        }

        // Switches to the highlighted window now.
        function commit(): void {
            root.commit();
        }

        // "open=<bool> shown=<bool> hold=<bool> index=<n> count=<n> window=<address>"
        function status(): string {
            return "open=" + root.open + " shown=" + root.revealed + " hold=" + root.hold + " index=" + root.index + " count=" + root.count
                + " window=" + (root.current !== null ? root.current.address : "");
        }
    }

    // ---- surface ----------------------------------------------------------------------------

    PanelWindow {
        id: panel

        screen: Desktop.screen
        // Stays mapped while the close ghost decays.
        visible: root.onScreen || crt.alive
        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: "cbox-switcher"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.revealed ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        FocusScope {
            id: keys

            anchors.fill: parent
            focus: true

            Keys.onPressed: event => root.keyPressed(event)
            Keys.onReleased: event => root.keyReleased(event)

            CrtSurface {
                id: crt

                anchors.fill: parent
                shown: root.onScreen
                grid: true

                Loader {
                    anchors.fill: parent
                    active: root.onScreen || crt.alive

                    sourceComponent: SwitcherView {
                        switcher: root
                        presence: root.presence
                    }
                }
            }
        }
    }
}
