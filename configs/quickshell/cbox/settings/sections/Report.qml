import QtQuick
import qs
import qs.deco

// A line of what is going on in a settings page: a `note` in the quiet colour, or
// in the urgent one when `problem` says it is a complaint. Empty text takes no
// room. Wraps to the page's width.
Item {
    id: root

    property alias text: line.text
    property bool problem: false

    visible: text !== ""
    implicitWidth: 440
    implicitHeight: visible ? line.implicitHeight + 16 : 0
    width: parent ? parent.width : implicitWidth

    RoleText {
        id: line

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        role: "note"
        wrapMode: Text.WordWrap
        color: root.problem ? Theme.urgT : Theme.mutedT
    }
}
