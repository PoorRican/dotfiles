import QtQuick
import qs
import qs.deco

// The DEFAULT tag of the device that new streams go to: a stair-cut accent outline
// around the word in the caption role. A plain label, not a control.
Item {
    id: root

    implicitWidth: 82
    implicitHeight: 22

    CutShape {
        anchors.fill: parent
        stair: true
        cut: 4
        steps: 1
        frame: "secondary"
        lineColor: Theme.accent
    }

    RoleText {
        // Tracking is added after the last glyph; shift back by half of it.
        x: Math.round((root.width - width) / 2 + tracking / 2)
        y: Math.round((root.height - height) / 2)
        role: "caption"
        text: "default"
        color: Theme.accT
    }
}
