import QtQuick
import qs
import qs.deco

// A heading inside a settings page: the group's name in tracked capitals (role
// `label`, fg2), then a 1 px edge rule to the right edge, 14 px apart. The page
// title above it is SettingHeading; this one only groups rows.
Item {
    id: root

    property alias text: caption.text

    implicitWidth: 440
    implicitHeight: 46
    width: parent ? parent.width : implicitWidth

    RoleText {
        id: caption

        x: 16
        y: 20
        role: "label"
        color: Theme.fg2
    }

    Rectangle {
        x: caption.x + caption.width + 14
        y: caption.y + Math.round(caption.height / 2)
        width: Math.max(0, root.width - x - 12)
        height: 1
        color: Theme.edge
    }
}
