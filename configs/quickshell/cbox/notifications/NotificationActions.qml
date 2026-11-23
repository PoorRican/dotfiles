pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.deco

// The action buttons of a notification: one per action the sender offered, only
// while the sender is still waiting for an answer. The "default" action is the
// click on the notification itself, not a button. Each is a deco Button; a critical
// notification's are `danger` (urgent instead of accent).
Flow {
    id: root

    required property var entry

    // Index of the button the keyboard cursor is on (-1: none).
    property int marked: -1
    // "regular" in a popup, "compact" in the drawer.
    property string size: "regular"
    property bool danger: false

    signal triggered(string identifier)

    spacing: 12
    visible: entry.live && entry.actions.length > 0

    Repeater {
        model: root.visible ? root.entry.actions : []

        delegate: Button {
            id: button

            required property var modelData
            required property int index

            label: modelData.text
            size: root.size
            danger: root.danger
            marked: root.marked === index
            onClicked: root.triggered(modelData.identifier)
        }
    }
}
