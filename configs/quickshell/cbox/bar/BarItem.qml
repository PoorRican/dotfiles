pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.dropdown
import qs.panel

// The base of every bar item: a strip-high cell with padding, hover, click
// handling, a tooltip and an optional drop-down. An item is one file in
// bar/items/ whose root is a BarItem, listed in bar/items/BarLayout.qml:
//
//   BarItem {                        // a label
//       text: "mem 3.1G"
//       tooltip: "memory"
//       onClicked: ...
//   }
//
//   BarItem {                        // a label that opens a panel
//       text: Qt.formatDateTime(clock.date, "HH:mm")
//       dropDown: DropDown {
//           name: "calendar"
//           implicitWidth: 320
//           implicitHeight: 280
//           CalendarView { anchors.fill: parent }
//       }
//   }
//
// Children are the item's content, laid out in a centred row after the label
// (if `text` is set). Use `tone` as the colour of anything you draw, so the item
// turns accent on hover and dark on accent while its drop-down is open. An item
// that hides itself sets `visible: false`; the bar closes the gap.
Item {
    id: root

    // The label. Empty: no label, only the content.
    property string text: ""

    // Colour of the label at rest.
    property color textColor: Theme.fg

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

    // Padding to the left and right of the content.
    property int padding: Theme.pad

    // The colour to draw with now.
    readonly property color tone: active ? Theme.bg : (hovered ? Theme.accent : textColor)

    readonly property bool hovered: mouse.containsMouse
    // Its drop-down is open: drawn in inverse video.
    readonly property bool active: dropDown !== null && dropDown.opened

    default property alias content: row.data

    // Left button, after the drop-down (if any) was toggled.
    signal clicked(var mouse)
    signal rightClicked(var mouse)
    signal middleClicked(var mouse)
    signal wheeled(var wheel)

    implicitWidth: row.implicitWidth + 2 * padding
    implicitHeight: Theme.barHeight
    height: parent ? parent.height : implicitHeight

    function _adopt(): void {
        if (dropDown !== null)
            dropDown.anchorItem = root;
    }

    onDropDownChanged: _adopt()
    Component.onCompleted: _adopt()

    Rectangle {
        anchors.fill: parent
        color: root.active ? Theme.accent : (root.hovered && root.interactive ? Theme.bgAlt : "transparent")
    }

    // Below the content, so content with its own MouseArea gets the events first.
    MouseArea {
        id: mouse

        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor

        onClicked: event => {
            if (event.button === Qt.LeftButton) {
                if (root.dropDown !== null)
                    root.dropDown.pointerToggle();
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

        anchors.centerIn: parent
        spacing: Theme.pad / 2

        PixelText {
            visible: root.text !== ""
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
