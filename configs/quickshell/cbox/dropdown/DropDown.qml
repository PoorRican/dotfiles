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
//   - opens at the bottom-left (`align: Qt.AlignLeft`) or bottom-right
//     (`Qt.AlignRight`) of `anchorItem`, kept on the screen, under the bar
//   - draws the frame; the content fills the area inside it
//   - wrapped in the CRT surface: warms up when opened, ghosts out when closed
//     and moves in from the top in hard steps
//   - takes the keyboard while open. Keys reach the item with active focus (the
//     content root when it has `focus: true`, or whatever `focusItem` names, is
//     focused on open); Esc closes unless the content accepts it first
//   - closes on a click anywhere outside (HyprlandFocusGrab, as the side panel)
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

    // Which edge of anchorItem the panel lines up with: Qt.AlignLeft or Qt.AlignRight.
    property int align: Qt.AlignLeft

    // The item that gets keyboard focus when the panel opens; the frame itself
    // when null.
    property Item focusItem: null

    // The content, inside the frame.
    default property alias content: body.data

    readonly property bool opened: DropDowns.current === name

    // The close ghost is still decaying.
    readonly property bool ghosting: crt.alive

    function open(): void {
        DropDowns.open(name);
    }

    function close(): void {
        DropDowns.closeIf(name);
    }

    function toggle(): void {
        DropDowns.toggle(name);
    }

    // A click outside closes the panel when the button goes down; the click that
    // completes on the bar item that owns the panel must not open it again.
    // True for a moment after such a dismissal.
    function justDismissed(): bool {
        return Date.now() - _clearedAt < 300;
    }

    // For a click on the owner of this panel.
    function pointerToggle(): void {
        if (opened)
            close();
        else if (!justDismissed())
            open();
    }

    // Works out the horizontal position from anchorItem. DropDowns.open() calls it.
    function place(): void {
        const width = screen !== null ? screen.width : 0;
        let x = 0;
        if (anchorItem !== null) {
            const left = anchorItem.mapToItem(null, 0, 0).x;
            x = align === Qt.AlignRight ? left + anchorItem.width - implicitWidth : left;
        }
        _x = Math.max(0, Math.min(Math.round(x), width - implicitWidth));
    }

    property int _x: 0
    property real _clearedAt: 0

    function _focusContent(): void {
        if (opened)
            (focusItem ?? keys).forceActiveFocus();
    }

    onOpenedChanged: {
        if (opened)
            Qt.callLater(_focusContent);
    }

    Component.onCompleted: DropDowns.register(root)
    Component.onDestruction: DropDowns.unregister(root)

    screen: Desktop.screen
    // Stays mapped while the close ghost decays.
    visible: opened || crt.alive
    anchors {
        top: true
        left: true
    }
    margins {
        left: root._x
        top: Theme.barVisible ? Theme.barHeight : 0
    }
    // Ignore the exclusive zones of other surfaces, so the margins are measured
    // from the screen edges: the bar's height is the top margin.
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "cbox-dropdown"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Outside-click dismissal, as in panel/Panel.qml: hyprland_focus_grab_v1
    // reports `cleared` when anything outside the window is clicked or touched.
    HyprlandFocusGrab {
        windows: [root]
        active: root.opened

        onCleared: {
            root._clearedAt = Date.now();
            root.close();
        }
    }

    FocusScope {
        id: keys

        anchors.fill: parent
        focus: true

        // Reached only for keys the focused content did not accept.
        Keys.onEscapePressed: root.close()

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
