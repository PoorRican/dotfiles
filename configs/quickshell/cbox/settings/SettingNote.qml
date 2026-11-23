import QtQuick
import qs
import qs.deco

// A muted explanatory paragraph between the rows of a settings section, in the
// `note` role. Wraps to the section's width.
Item {
    id: root

    property alias text: note.text

    implicitWidth: 440
    implicitHeight: note.implicitHeight + 16
    width: parent ? parent.width : implicitWidth

    RoleText {
        id: note

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        role: "note"
        wrapMode: Text.WordWrap
        color: Theme.mutedT
    }
}
