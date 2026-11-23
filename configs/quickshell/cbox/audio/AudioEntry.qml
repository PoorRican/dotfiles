import QtQuick
import qs
import qs.deco

// One line of the audio drop-down the keyboard cursor can stand on: a device, a
// volume, a stream to move. The panel (AudioPanel.qml) owns the cursor and sets
// `marked`; the entry answers
//   clicked     a click that no control inside took
//   activated   Enter or Space on the marked entry
//   adjusted    Left (-1) or Right (+1) on the marked entry
//   pointed     the pointer came over it: the panel moves the cursor here
// Put the content inside; it fills the line (it is 56 px tall and as wide as the
// panel's column, 412 px; the plate is the inner 54 px).
//
// The look is the shell's one "selected row" idiom (settings/SettingRow.qml): a
// stair-cut accent plate and a 2 px accent bar on the left edge. Two layers:
//   chosen  the line shows a choice that was made (the default device): the
//           plate at 16 % accent, whether or not the cursor is there
//   marked  the cursor (or the pointer) is here: a further 10 % accent, so a
//           cursor on the default device is the brighter of the two and a cursor
//           elsewhere is the quieter plate
// Either one draws the bar. Both fade over Theme.durFast.
Item {
    id: root

    default property alias content: holder.data

    property bool marked: false
    property bool chosen: false

    // Tells the panel which line this is where it matters ("output-volume").
    property string role: ""

    readonly property bool isEntry: true

    signal clicked
    signal activated
    signal adjusted(int direction)
    signal pointed

    implicitHeight: 56
    width: parent ? parent.width : implicitWidth

    Item {
        anchors.fill: parent
        anchors.topMargin: 1
        anchors.bottomMargin: 1
        opacity: root.chosen ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durFast
                easing.type: Theme.easeOut
            }
        }

        CutShape {
            anchors.fill: parent
            stair: true
            fillColor: Theme.acc16
        }
    }

    Item {
        anchors.fill: parent
        anchors.topMargin: 1
        anchors.bottomMargin: 1
        opacity: root.marked ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durFast
                easing.type: Theme.easeOut
            }
        }

        CutShape {
            anchors.fill: parent
            stair: true
            fillColor: Theme.acc10
        }
    }

    Rectangle {
        x: 0
        y: 7
        width: 2
        height: root.height - 14
        color: Theme.accent
        opacity: root.chosen || root.marked ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durFast
                easing.type: Theme.easeOut
            }
        }
    }

    // Below the content, so a control with its own MouseArea gets the click.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: root.pointed()
        onClicked: root.clicked()
    }

    Item {
        id: holder

        anchors.fill: parent
    }
}
