import QtQuick
import qs

// One line of the audio drop-down the keyboard cursor can stand on: a device, a
// volume, a stream to move. The panel (AudioPanel.qml) owns the cursor and sets
// `marked`; the entry answers
//   clicked     a click that no control inside took
//   activated   Enter or Space on the marked entry
//   adjusted    Left (-1) or Right (+1) on the marked entry
//   pointed     the pointer came over it: the panel moves the cursor here
// Put the content inside; it fills the line.
Item {
    id: root

    default property alias content: holder.data

    property bool marked: false

    // Tells the panel which line this is where it matters ("output-volume").
    property string role: ""

    readonly property bool isEntry: true

    signal clicked
    signal activated
    signal adjusted(int direction)
    signal pointed

    implicitHeight: Theme.fontSize + 2 * Theme.pad
    width: parent ? parent.width : implicitWidth

    Rectangle {
        anchors.fill: parent
        color: root.marked ? Theme.bgAlt : "transparent"
        border.width: root.marked ? Theme.border : 0
        border.color: Theme.accentDim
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
        anchors.leftMargin: Theme.pad
        anchors.rightMargin: Theme.pad
    }
}
