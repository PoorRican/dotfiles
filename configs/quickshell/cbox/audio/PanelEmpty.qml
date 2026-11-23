import QtQuick
import qs
import qs.deco

// Nothing to list: a glyph in mutedT and the sentence in fg2, in the place a list
// row would be ("No input device"). The sentence wraps when it is long.
Item {
    id: root

    property string glyph: ""
    property alias text: sentence.text

    width: parent ? parent.width : 0
    height: Math.max(30, sentence.implicitHeight + 8)

    Icon {
        x: 22
        anchors.verticalCenter: parent.verticalCenter
        glyph: root.glyph
        size: 16
        color: Theme.mutedT
    }

    RoleText {
        id: sentence

        x: 43
        anchors.verticalCenter: parent.verticalCenter
        width: root.width - 43 - 12
        role: "value"
        wrapMode: Text.WordWrap
        color: Theme.fg2
    }
}
