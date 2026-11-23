pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.dropdown
import qs.deco

// The base of every bar item: a strip-high cell with padding, hover, click
// handling, a tooltip and an optional drop-down. An item is one file in
// bar/items/ whose root is a BarItem, listed in bar/items/BarLayout.qml:
//
//   BarItem {                        // a label
//       text: "Miles Davis"
//       tooltip: "now playing"
//       onClicked: ...
//   }
//
//   BarItem {                        // a glyph that opens a panel
//       Icon { glyph: "\uf013"; color: parent.tone }
//       dropDown: DropDown {
//           name: "settings"
//           implicitWidth: 440
//           implicitHeight: 160
//           SettingsView { anchors.fill: parent }
//       }
//   }
//
// Children are the item's content, laid out in a centred row after the label
// (if `text` is set). Use `tone` as the colour of anything you draw: it lifts on
// hover and turns accent while the item's drop-down is open. An item that hides
// itself sets `visible: false`; the bar closes the gap.
//
// Nothing on the bar is boxed: hover is a faint accent plate and an open drop-down
// adds the short underline (BarPlate). An item with parts of its own sets
// `plate: false` and draws plates under them.
Item {
    id: root

    // The label. Empty: no label, only the content.
    property string text: ""

    // Colour of the label and of the glyphs at rest.
    property color textColor: Theme.fg2

    // Shown beneath the item after a short hover. Plain text, may be multi-line.
    property string tooltip: ""

    // The item the tooltip points at, and whether it shows (the item is hovered,
    // by default). An item with parts of its own sets both to the hovered part.
    property Item tooltipOwner: root
    property bool tooltipWanted: hovered

    // The panel this item opens on click. Declared inline: `dropDown: DropDown { ... }`.
    property DropDown dropDown: null

    // false: the item is an indicator; no hover, no clicks of its own. Children
    // with their own MouseArea work either way.
    property bool interactive: true

    // false: the item draws no plate of its own (it has parts that do).
    property bool plate: true

    // How far the pointer's area reaches below the strip: the clock's crown hangs under it.
    property int extendBottom: 0

    // Padding to the left and right of the content.
    property int padding: Theme.pad + 4
    property int paddingLeft: padding
    property int paddingRight: padding

    // The colour to draw with now.
    readonly property color tone: active ? Theme.accT : (hovered && interactive ? Theme.fg : textColor)

    readonly property bool hovered: mouse.containsMouse
    // Its drop-down is open.
    readonly property bool active: dropDown !== null && dropDown.opened

    // Where the pointer is, in the item's pixels (for items with parts).
    readonly property real pointerX: mouse.mouseX

    default property alias content: row.data

    // Drawn under the plate and the content, in the item's own pixels (a standing tint).
    property alias underlay: under.data

    // Left button, after the drop-down (if any) was toggled.
    signal clicked(var mouse)
    signal rightClicked(var mouse)
    signal middleClicked(var mouse)
    signal wheeled(var wheel)

    implicitWidth: row.implicitWidth + paddingLeft + paddingRight
    implicitHeight: Theme.barHeight
    height: parent ? parent.height : implicitHeight

    function _adopt(): void {
        if (dropDown !== null)
            dropDown.anchorItem = root;
    }

    onDropDownChanged: _adopt()
    Component.onCompleted: _adopt()

    Item {
        id: under

        anchors.fill: parent
    }

    BarPlate {
        anchors.fill: parent
        visible: root.plate
        hovered: root.hovered && root.interactive
        active: root.active
    }

    // Below the content, so content with its own MouseArea gets the events first.
    MouseArea {
        id: mouse

        anchors.fill: parent
        anchors.bottomMargin: -root.extendBottom
        enabled: root.interactive
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor

        onClicked: event => {
            if (event.button === Qt.LeftButton) {
                if (root.dropDown !== null)
                    root.dropDown.toggle();
                root.clicked(event);
            } else if (event.button === Qt.RightButton) {
                root.rightClicked(event);
            } else {
                root.middleClicked(event);
            }
        }

        onWheel: event => root.wheeled(event)
    }

    Row {
        id: row

        x: root.paddingLeft
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.pad

        RoleText {
            visible: root.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            role: "value"
            text: root.text
            color: root.tone
        }
    }

    BarTooltip {
        owner: root.tooltipOwner
        text: root.tooltip
        wanted: root.tooltip !== "" && root.tooltipWanted && DropDowns.current === ""
    }
}
