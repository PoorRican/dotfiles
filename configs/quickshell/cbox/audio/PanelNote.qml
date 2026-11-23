import QtQuick
import qs
import qs.deco

// An explanation under a list: `note` text, wrapped, in the quiet tone by default
// (urgent only where something is actually wrong). Put it in a Column that is 412 px
// wide; the text is inset 12 px.
Item {
    id: root

    property alias text: body.text
    property alias color: body.color

    width: parent ? parent.width : 0
    height: body.implicitHeight + 12

    RoleText {
        id: body

        x: 12
        y: 2
        width: root.width - 24
        role: "note"
        wrapMode: Text.WordWrap
        color: Theme.mutedT
    }
}
