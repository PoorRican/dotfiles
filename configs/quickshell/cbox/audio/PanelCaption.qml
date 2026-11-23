import QtQuick
import qs
import qs.deco

// A section caption of the audio and capture drop-downs: the label, then a 1 px rule
// to the right edge, 14 px apart. `aside` is a state written at the right end (the
// capture panel's "3 in use"); the rule stops 14 px short of it.
//
// 29 px tall: the label's centre is 6 px from the top, the first line of the section
// starts 17 px below that row. Put it in a Column that is 412 px wide (the panel's
// width less the 14 px its line plates keep from the sheet); the text is inset 12 px
// more, which is 26 px from the sheet.
Item {
    id: root

    property alias text: label.text
    property string aside: ""
    property color asideColor: Theme.mutedT

    width: parent ? parent.width : 0
    height: 29

    RoleText {
        id: label

        x: 12
        y: Math.round(6 - implicitHeight / 2)
        role: "label"
        color: Theme.fg2
    }

    RoleText {
        id: stateText

        // The tracking after the last glyph is empty: pull the ink to the margin.
        anchors.right: parent.right
        anchors.rightMargin: 12 - tracking
        y: Math.round(6 - implicitHeight / 2)
        visible: root.aside !== ""
        role: "caption"
        text: root.aside
        color: root.asideColor
    }

    Rectangle {
        x: label.x + label.width + 14
        y: 6
        width: Math.max(0, (stateText.visible ? stateText.x - 14 : root.width - 12) - x)
        height: 1
        color: Theme.edge
    }
}
