pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs
import qs.crt
import qs.dropdown
import qs.windows

// The overview: every workspace from 1 to 10 as a tile with its windows drawn
// where they are, a row of scratchpads, and a rail of applications, over the whole
// screen. Click a window to go to it; drag one onto another tile to move it
// there; type to filter by title or application (the rest dims); Enter goes to the
// first match; Esc closes.
//
// Keys (while it is open; Hyprland binds Super+O, configs/hypr/hyprland.lua):
//   letters, digits   filter. With an empty filter the digits 1-9 activate the rail
//                     entries instead; `/` starts a filter that may begin with a digit
//   Backspace         delete a character; Ctrl+U clears the filter
//   arrows, Tab       move the selection (Tab: reading order, tiles 1 to 10 then scratchpads)
//   Enter             go to the selected window; with a filter, the first match
//   1-9               activate rail entry n (see OverviewState.activateRail)
//   Esc               close
//
// Snapshots are taken when it opens, a few at a time (windows/SnapshotQueue.qml);
// the overview is up at once and its windows fill in.
//
// IPC (`quickshell ipc -c cbox call overview <function>`): open, close, toggle,
// status. Not `show`: the CLI parses `ipc call overview show` as the `ipc show`
// subcommand.
Scope {
    id: root

    property bool open: false

    // How far the overview has come in, 0 to 1: the glass fades in and the
    // content rises a few pixels over Theme.durSlow; it all fades out over
    // Theme.durFast when the overview goes. Nothing waits for it: the keys, the
    // focus and the switch itself are done by the time it starts to fade.
    // Zero-length while the CRT look is on.
    property real presence: 0

    // The surface is mapped: the overview is open, or it is still fading out.
    readonly property bool onScreen: open || presence > 0

    onOpenChanged: {
        if (open) {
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
        duration: Theme.durSlow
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

    // What the overview is doing (filter, selection, rail, drag).
    readonly property alias st: model

    OverviewState {
        id: model

        active: root.open

        onCloseRequested: root.close()
    }

    Component.onCompleted: Windows.start()

    // While it is up the overview keeps its windows' geometry current.
    Binding {
        target: Windows
        property: "tracking"
        value: root.open
    }

    function openView(): void {
        if (open)
            return;
        DropDowns.close();
        Windows.refresh();
        Windows.syncScratchpads();
        st.reset();
        open = true;
        Qt.callLater(focusKeys);
    }

    // Closes. A name prompt that is up is dropped with it.
    function close(): void {
        if (!open)
            return;
        st.cancelCreate();
        open = false;
    }

    function toggle(): void {
        if (open)
            close();
        else
            openView();
    }

    function focusKeys(): void {
        if (open && !st.creating)
            keys.forceActiveFocus();
    }

    // The name prompt closed: the keys come back to the overview.
    Connections {
        target: model

        function onCreatingChanged(): void {
            if (!root.st.creating)
                Qt.callLater(root.focusKeys);
        }
    }

    // ---- keys ---------------------------------------------------------------------------

    // The arrow keys: the nearest window that way, by where the tiles are drawn.
    function _move(dx: int, dy: int): void {
        if (loader.item !== null)
            loader.item.moveSelection(dx, dy);
    }

    function keyPressed(event: var): void {
        if (!open)
            return;
        event.accepted = true;
        const ctrl = (event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) !== 0;
        if (st.creating) {
            // The prompt's own TextInput takes the text; only what it let through gets here.
            if (event.key === Qt.Key_Escape)
                st.cancelCreate();
            return;
        }
        switch (event.key) {
        case Qt.Key_Escape:
            close();
            return;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            st.commit();
            return;
        case Qt.Key_Left:
            _move(-1, 0);
            return;
        case Qt.Key_Right:
            _move(1, 0);
            return;
        case Qt.Key_Up:
            _move(0, -1);
            return;
        case Qt.Key_Down:
            _move(0, 1);
            return;
        case Qt.Key_Tab:
            st.step(1);
            return;
        case Qt.Key_Backtab:
            st.step(-1);
            return;
        case Qt.Key_Backspace:
            st.backspace();
            return;
        default:
            break;
        }
        if (ctrl) {
            if (event.key === Qt.Key_U)
                st.clearFilter();
            else
                event.accepted = false;
            return;
        }
        const text = event.text;
        if (text.length !== 1 || text < " ") {
            event.accepted = false;
            return;
        }
        if (text === "/" && !st.typing && !st.filtering) {
            st.typing = true;
            return;
        }
        if (!st.typing && !st.filtering && text >= "1" && text <= "9") {
            st.activateRail(text.charCodeAt(0) - 49);
            return;
        }
        st.type(text);
    }

    // ---- IPC ------------------------------------------------------------------------------

    IpcHandler {
        target: "overview"

        function open(): void {
            root.openView();
        }

        function close(): void {
            root.close();
        }

        function toggle(): void {
            root.toggle();
        }

        // "open=<bool> filter=<text> selected=<address> windows=<n> captures=<n> waiting=<n>": captures are the
        // snapshot slots in use, waiting the snapshots in line for one.
        function status(): string {
            return "open=" + root.open + " filter=" + root.st.filter + " selected=" + root.st.selected + " windows=" + root.st.ordered.length
                + " captures=" + SnapshotQueue.running + " waiting=" + SnapshotQueue.waiting();
        }

        // Where the tiles, window thumbnails and rail entries are drawn, as JSON ({} while closed). For tests.
        function layout(): string {
            return loader.item !== null ? loader.item.describe() : "{}";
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

        WlrLayershell.namespace: "cbox-overview"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        FocusScope {
            id: keys

            anchors.fill: parent
            focus: true

            Keys.onPressed: event => root.keyPressed(event)

            CrtSurface {
                id: crt

                anchors.fill: parent
                shown: root.onScreen
                grid: true

                Loader {
                    id: loader

                    anchors.fill: parent
                    active: root.onScreen || crt.alive

                    sourceComponent: OverviewView {
                        st: root.st
                        presence: root.presence
                    }
                }
            }
        }
    }
}
