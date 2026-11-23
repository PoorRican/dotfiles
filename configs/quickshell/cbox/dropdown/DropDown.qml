pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.crt

// A panel that opens beneath a bar item. Declare one inside the bar item that
// owns it (see bar/BarItem.qml `dropDown`), or anywhere, and put the content in
// it:
//
//   DropDown {
//       name: "calendar"            // unique; what IPC and DropDowns.toggle() use
//       implicitWidth: 440          // the sheet's size, in px
//       implicitHeight: 160
//       CalendarView { anchors.fill: parent }
//   }
//
// What the framework does for every drop-down:
//   - one at a time: DropDowns.current is the only open one (see DropDowns.qml)
//   - hangs from the bar: its top edge is the bar's bottom edge, and it is
//     centred on `anchorItem` (the bar item that owns it), moved in as far as
//     needed to lie wholly on the screen with `margin` to spare. While one is
//     open the bar is shown (BarState), docked or revealed over a fullscreen
//     window, so there is always a bar to hang from
//   - an `anchorItem` that is hidden (the capture item while nothing is captured)
//     is replaced by the nearest visible item of its row, so the panel still
//     opens at its place in the bar; with no anchor at all it opens mid-screen
//   - `kind: "shaft"` is the calendar's: the crown of the clock grows into it, so
//     it hangs from the crown's foot and is as wide as the crown's inner step
//   - is part of the bar's glass: the bar, the crown and the open drop-down are
//     one polygon (Deco.barOutline), drawn by bar/Bar.qml, so the compositor
//     blurs one shape and no seam shows where they join. The drop-down itself
//     only holds the content, which fills the sheet's whole box (the content pads
//     itself), and rolls the sheet down from the seam when it opens
//   - wrapped in the CRT surface: with the CRT look on it warms up when opened,
//     ghosts out when closed and moves in from the top in hard steps; with it off
//     (the default) the sheet rolls down and up, eased (Theme.dur*)
//   - takes the keyboard while open: the bar's window asks the compositor for
//     keyboard focus on demand while any drop-down is open. Keys reach the item
//     with active focus (the content root when it has `focus: true`, or whatever
//     `focusItem` names, is focused on open); Esc closes unless the content
//     accepts it first
//   - closes on a click anywhere outside it and its bar: a HyprlandFocusGrab of
//     the bar's window (DropHost). A click on the bar is not outside, so it
//     reaches the bar item: on another item it closes this panel and opens that
//     item's, in one click; on the owner it closes the panel (BarItem). The click
//     that closes the panel from outside is not delivered to the window under it:
//     Hyprland hands a press to the surface that holds the grab, then ends the grab.
//
// The bar's window does not take `WlrKeyboardFocus.Exclusive`: Hyprland sends all
// pointer input to a layer with exclusive keyboard focus, wherever the pointer
// is, so nothing outside it could be clicked and the grab would never end. The
// grab itself hands the keyboard to the window.
//
// The content is told apart from the framework by `opened`: bind to it to reset
// state on open.
Item {
    id: root

    // Unique name: the key of DropDowns and of the IPC calls.
    required property string name

    // "drop" (hangs from the bar's lower edge) or "shaft" (the calendar: hangs from
    // the foot of the crown, as wide as its inner step).
    property string kind: "drop"

    // The bar item the panel opens beneath. A BarItem sets this itself; set it
    // before open() for a drop-down whose owner changes (see TrayItem).
    property Item anchorItem: null

    // The item that gets keyboard focus when the panel opens; the frame itself
    // when null.
    property Item focusItem: null

    // Least distance in px to the screen edges.
    property int margin: Theme.pad / 2

    // The content, inside the sheet.
    default property alias content: body.data

    readonly property bool opened: DropDowns.current === name
    readonly property bool shaft: kind === "shaft"

    // How much of the sheet is out, 0..1: eased while the CRT look is off, the
    // CRT surface's own stepped progress while it is on.
    readonly property real reveal: Theme.crt ? crt.progress : _eased

    // The close is still running.
    readonly property bool ghosting: !opened && reveal > 0

    // Where the sheet is, in the bar window's pixels. Its top edge is the seam.
    readonly property int sheetX: _x
    readonly property int sheetY: shaft ? Theme.barHeight + Theme.crown.depth : Theme.barHeight
    readonly property int sheetWidth: shaft ? Theme.crown.shaftWidth : Math.round(implicitWidth)
    readonly property int sheetHeight: Math.round(implicitHeight)

    // The bottom edge of the sheet as drawn now.
    readonly property int bottomEdge: sheetY + Math.round(sheetHeight * reveal)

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
        const layer = DropDowns.layer;
        const width = layer !== null ? layer.width : 0;
        let item = anchorItem;
        if (item !== null && (!item.visible || item.width <= 0))
            item = _neighbour(item);
        const centre = item !== null ? item.mapToItem(null, item.width / 2, 0).x : width / 2;
        const x = Math.round(centre - sheetWidth / 2);
        _x = Math.max(margin, Math.min(x, width - sheetWidth - margin));
    }

    property int _x: 0
    property real _eased: 0

    function _focusContent(): void {
        if (opened)
            (focusItem ?? keys).forceActiveFocus();
    }

    onOpenedChanged: {
        if (opened) {
            DropDowns.drawn = root;
            Qt.callLater(_focusContent);
            _roll(1);
        } else {
            BarState.pointerOnDropDown(name, false);
            _roll(0);
        }
    }

    // Eased motion of the sheet: a little slower down than up, never bouncing.
    function _roll(to: real): void {
        roll.stop();
        roll.to = to;
        roll.duration = to > 0 ? Theme.durSlow : Theme.durBase;
        roll.easing.type = to > 0 ? Theme.easeOut : Theme.easeInOut;
        roll.restart();
    }

    // Once the close has finished, the bar's glass lets go of it.
    onRevealChanged: {
        if (!opened && reveal <= 0 && DropDowns.drawn === root)
            DropDowns.drawn = null;
    }

    // Places the panel again, once the move that asked for it has settled.
    function _replace(): void {
        if (opened)
            Qt.callLater(root.place);
    }

    onSheetWidthChanged: _replace()

    Component.onCompleted: DropDowns.register(root)
    Component.onDestruction: DropDowns.unregister(root)

    // The anchor and the row that carries it move when bar items appear or change
    // size, and the bar can be laid out after the drop-down opened (it is not
    // mapped while hidden behind a fullscreen window).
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
        target: DropDowns.layer

        function onWidthChanged(): void {
            root._replace();
        }
    }

    Connections {
        target: BarState

        function onShownChanged(): void {
            root._replace();
        }
    }

    NumberAnimation {
        id: roll

        target: root
        property: "_eased"
    }

    parent: DropDowns.layer
    visible: DropDowns.drawn === root
    x: sheetX
    y: sheetY
    width: sheetWidth
    height: sheetHeight

    // The part of the sheet that is out so far; the content stays where it is and
    // is uncovered from the seam down.
    Item {
        id: clipper

        width: root.width
        height: Math.round(root.height * root.reveal)
        clip: true

        // The pointer is on the panel: a revealed bar stays up.
        HoverHandler {
            onHoveredChanged: BarState.pointerOnDropDown(root.name, hovered)
        }

        CrtSurface {
            id: crt

            width: root.width
            height: root.height
            shown: Theme.crt ? root.opened : (root.opened || root._eased > 0)
            slide: true
            slideFrom: "top"
            grid: true

            FocusScope {
                id: keys

                anchors.fill: parent
                focus: true

                // Reached only for keys the focused content did not accept.
                Keys.onEscapePressed: root.close()

                Item {
                    id: body

                    anchors.fill: parent
                    opacity: Theme.crt ? 1 : Math.min(1, root.reveal * 1.5)
                }
            }
        }
    }
}
