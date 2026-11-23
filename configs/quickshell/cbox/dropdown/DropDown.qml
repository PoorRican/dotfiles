pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.crt

// A panel that opens beneath a bar item. Declare one inside the bar item that
// owns it (see bar/BarItem.qml `dropDown`), or anywhere, and put the content in
// it:
//
//   DropDown {
//       name: "calendar"            // unique; what IPC and DropDowns.toggle() use
//       implicitWidth: 320          // the panel size, in px
//       implicitHeight: 280
//       CalendarView { anchors.fill: parent }
//   }
//
// What the framework does for every drop-down:
//   - one at a time: DropDowns.current is the only open one (see DropDowns.qml)
//   - hangs from the bar: its top edge is the bar's bottom edge, and it is
//     centred on `anchorItem` (the bar item that owns it), moved in as far as
//     needed to lie wholly on the screen with `margin` to spare. It is on the
//     bar's screen. While one is open the bar is shown (BarState), docked or
//     revealed over a fullscreen window, so there is always a bar to hang from
//   - an `anchorItem` that is hidden (the capture item while nothing is captured)
//     is replaced by the nearest visible item of its row, so the panel still
//     opens at its place in the bar; with no anchor at all it opens mid-screen
//   - draws the frame; the content fills the area inside it
//   - wrapped in the CRT surface: warms up when opened, ghosts out when closed
//     and moves in from the top in hard steps
//   - takes the keyboard while open. Keys reach the item with active focus (the
//     content root when it has `focus: true`, or whatever `focusItem` names, is
//     focused on open); Esc closes unless the content accepts it first
//   - closes on a click anywhere outside it and its bar: a HyprlandFocusGrab of
//     the panel and the bar window. A click on the bar is not outside, so it
//     reaches the bar item: on another item it closes this panel and opens that
//     item's, in one click; on the owner it closes the panel (BarItem). The click
//     that closes the panel from outside is not delivered to the window under it:
//     Hyprland hands a press to the surface that holds the grab, then ends the grab.
//
// The panel does not take `WlrKeyboardFocus.Exclusive`: Hyprland sends all
// pointer input to a layer with exclusive keyboard focus, wherever the pointer
// is, so nothing outside it could be clicked and the grab would never end. The
// grab itself hands the keyboard to the panel.
//
// The content is told apart from the framework by `opened`: bind to it to reset
// state on open.
PanelWindow {
    id: root

    // Unique name: the key of DropDowns and of the IPC calls.
    required property string name

    // The bar item the panel opens beneath. A BarItem sets this itself; set it
    // before open() for a drop-down whose owner changes (see TrayItem).
    property Item anchorItem: null

    // The item that gets keyboard focus when the panel opens; the frame itself
    // when null.
    property Item focusItem: null

    // Least distance in px to the screen edges.
    property int margin: Theme.pad / 2

    // The content, inside the frame.
    default property alias content: body.data

    readonly property bool opened: DropDowns.current === name

    // The close ghost is still decaying.
    readonly property bool ghosting: crt.alive

    // The bar window, if there is one.
    readonly property var barWindow: BarState.window

    function open(): void {
        DropDowns.open(name);
    }

    function close(): void {
        DropDowns.closeIf(name);
    }

    function toggle(): void {
        DropDowns.toggle(name);
    }

    // The nearest visible bar item after `item` in its row, else before it: what
    // a hidden item's panel hangs from. Null when the row has none.
    function _neighbour(item: Item): var {
        const row = item.parent;
        if (row === null || row === undefined)
            return null;
        const kids = row.children;
        let at = -1;
        for (let i = 0; i < kids.length; ++i) {
            if (kids[i] === item)
                at = i;
        }
        const usable = kid => kid.dropDown !== undefined && kid.visible && kid.width > 0;
        for (let i = at + 1; i < kids.length; ++i) {
            if (usable(kids[i]))
                return kids[i];
        }
        for (let i = at - 1; i >= 0; --i) {
            if (usable(kids[i]))
                return kids[i];
        }
        return null;
    }

    // Works out the horizontal position from anchorItem. DropDowns.open() calls it,
    // and it runs again while the panel is open if the anchor or the panel moves.
    function place(): void {
        const width = screen !== null ? screen.width : 0;
        let item = anchorItem;
        if (item !== null && (!item.visible || item.width <= 0))
            item = _neighbour(item);
        const centre = item !== null ? item.mapToItem(null, item.width / 2, 0).x : width / 2;
        const x = Math.round(centre - implicitWidth / 2);
        _x = Math.max(margin, Math.min(x, width - implicitWidth - margin));
    }

    property int _x: 0

    function _focusContent(): void {
        if (opened)
            (focusItem ?? keys).forceActiveFocus();
    }

    onOpenedChanged: {
        if (opened)
            Qt.callLater(_focusContent);
        else
            BarState.pointerOnDropDown(name, false);
    }

    // Places the panel again, once the move that asked for it has settled.
    function _replace(): void {
        if (opened)
            Qt.callLater(root.place);
    }

    onImplicitWidthChanged: _replace()

    Component.onCompleted: DropDowns.register(root)
    Component.onDestruction: DropDowns.unregister(root)

    // The anchor and the row that carries it move when bar items appear or change
    // size. When the bar is not mapped (hidden, behind a fullscreen window) the
    // drop-down opens before the bar has been laid out; it is placed again once the
    // bar is drawn.
    Connections {
        target: root.anchorItem

        function onXChanged(): void {
            root._replace();
        }

        function onWidthChanged(): void {
            root._replace();
        }

        function onVisibleChanged(): void {
            root._replace();
        }
    }

    Connections {
        target: root.anchorItem !== null ? root.anchorItem.parent : null

        function onXChanged(): void {
            root._replace();
        }

        function onWidthChanged(): void {
            root._replace();
        }
    }

    Connections {
        target: root.barWindow

        function onWidthChanged(): void {
            root._replace();
        }

        function onVisibleChanged(): void {
            root._replace();
        }
    }

    Connections {
        target: BarState

        function onShownChanged(): void {
            root._replace();
        }
    }

    screen: root.barWindow !== null && root.barWindow.screen !== null ? root.barWindow.screen : Desktop.screen
    // Stays mapped while the close ghost decays.
    visible: opened || crt.alive
    anchors {
        top: true
        left: true
    }
    margins {
        left: root._x
        // The bar's height: its bottom edge, which the panel's top edge touches.
        top: Theme.barHeight
    }
    // Ignore the exclusive zones of other surfaces, so the margins are measured
    // from the screen edges.
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "cbox-dropdown"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Outside-click dismissal through hyprland_focus_grab_v1: `cleared` fires when
    // anything outside the grabbed windows is clicked or touched. The bar is in it
    // so that its items stay clickable; see the header.
    HyprlandFocusGrab {
        windows: root.barWindow !== null ? [root, root.barWindow] : [root]
        active: root.opened

        onCleared: root.close()
    }

    FocusScope {
        id: keys

        anchors.fill: parent
        focus: true

        // Reached only for keys the focused content did not accept.
        Keys.onEscapePressed: root.close()

        // The pointer is on the panel: a revealed bar stays up.
        HoverHandler {
            onHoveredChanged: BarState.pointerOnDropDown(root.name, hovered)
        }

        CrtSurface {
            id: crt

            anchors.fill: parent
            shown: root.opened
            slide: true
            slideFrom: "top"
            grid: true

            Rectangle {
                anchors.fill: parent
                color: Theme.bg
                border.width: Theme.border
                border.color: Theme.accentDim
            }

            Item {
                id: body

                anchors.fill: parent
                anchors.margins: Theme.border
            }
        }
    }
}
