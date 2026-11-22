pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.panel

// The action buttons of a notification: one per action the sender offered, only
// while the sender is still waiting for an answer. The "default" action is the
// click on the notification itself, not a button.
Flow {
    id: root

    required property var entry

    // Index of the button the keyboard cursor is on (-1: none).
    property int marked: -1

    signal triggered(string identifier)

    spacing: Theme.pad / 2
    visible: entry.live && entry.actions.length > 0

    Repeater {
        model: root.visible ? root.entry.actions : []

        delegate: PixelButton {
            id: button

            required property var modelData
            required property int index

            label: modelData.text
            marked: root.marked === index
            onClicked: root.triggered(modelData.identifier)
        }
    }
}
