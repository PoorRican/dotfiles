import QtQuick
import qs
import qs.deco

// A section's heading in the overview: its name in tracked capitals and a hairline
// to the edge. The owner sets the width and the height (the space the heading
// takes, text and gap under it).
Item {
    id: root

    property alias text: caption.text

    RoleText {
        id: caption

        role: "heading"
        color: Theme.mutedT
    }

    Rectangle {
        x: Math.round(caption.inkWidth) + 18
        y: Math.round(caption.height / 2)
        width: Math.max(0, root.width - x)
        height: 1
        color: Theme.edge
    }
}
