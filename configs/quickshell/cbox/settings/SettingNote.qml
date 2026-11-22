import QtQuick
import qs
import qs.panel

// A muted explanatory paragraph between the rows of a settings section. Wraps
// to the section's width.
Item {
    id: root

    property alias text: note.text

    implicitWidth: 380
    implicitHeight: note.implicitHeight + Theme.pad
    width: parent ? parent.width : implicitWidth

    PixelText {
        id: note

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Theme.pad
        anchors.rightMargin: Theme.pad
        anchors.verticalCenter: parent.verticalCenter
        wrapMode: Text.WordWrap
        color: Theme.muted
    }
}
