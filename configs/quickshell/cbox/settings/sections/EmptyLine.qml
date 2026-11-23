import QtQuick
import qs
import qs.deco

// What a list says when it has nothing in it: an optional glyph and the sentence
// in italics (the audio drop-down's "No input device"). Not a row: the cursor
// never lands on it.
Item {
    id: root

    property string text: ""
    property string glyph: ""

    implicitWidth: 440
    implicitHeight: 36
    width: parent ? parent.width : implicitWidth

    Row {
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 14

        Icon {
            visible: root.glyph !== ""
            anchors.verticalCenter: parent.verticalCenter
            glyph: root.glyph
            color: Theme.mutedT
        }

        RoleText {
            anchors.verticalCenter: parent.verticalCenter
            role: "value"
            font.italic: true
            text: root.text
            color: Theme.fg2
        }
    }
}
