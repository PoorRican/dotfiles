pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs
import qs.panel

// One notification in the drawer: urgency stripe, picture, summary, age, body,
// action buttons (while the sender still waits) and a clear button. A click on
// the row runs the default action.
Item {
    id: root

    required property var entry

    // Under the keyboard cursor / the pointer.
    property bool marked: false
    // Arrived since the drawer was last looked at.
    property bool fresh: false
    // "5m", "2h": how long ago.
    property string age: ""

    // A click on the row itself.
    signal activated
    signal cleared
    // The pointer moved onto the row.
    signal entered
    signal actionTriggered(string identifier)

    readonly property color stripe: entry.urgency === NotificationUrgency.Critical ? Theme.urgent
        : entry.urgency === NotificationUrgency.Low ? Theme.edge : Theme.accent
    // What the sender no longer waits for is dimmed.
    readonly property color ink: !entry.live || entry.urgency === NotificationUrgency.Low ? Theme.muted : Theme.fg

    readonly property int pad: Theme.pad

    implicitHeight: content.height + 2 * pad
    height: implicitHeight

    Rectangle {
        anchors.fill: parent
        color: root.marked ? Theme.bgAlt : "transparent"
        border.width: root.marked ? Theme.border : 0
        border.color: Theme.accentDim
    }

    Rectangle {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Theme.border + 1
        color: root.stripe
    }

    // Under the content, so the buttons and links in it take their own clicks.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        // Real motion only, so a list that scrolls under a resting pointer keeps the keyboard cursor.
        onPositionChanged: root.entered()
        onClicked: root.activated()
    }

    Item {
        id: content

        x: root.pad + Theme.border + 1
        y: root.pad
        width: root.width - 2 * root.pad - Theme.border - 1
        height: Math.max(picture.height, column.height)

        NotificationImage {
            id: picture

            entry: root.entry
            size: 28
        }

        Column {
            id: column

            anchors.left: picture.right
            anchors.leftMargin: picture.visible ? root.pad : 0
            anchors.right: parent.right
            spacing: Theme.pad / 2

            Item {
                width: parent.width
                height: summary.implicitHeight

                Rectangle {
                    id: mark

                    visible: root.fresh
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.pad - 2
                    height: Theme.pad - 2
                    color: Theme.accent
                }

                PixelText {
                    id: summary

                    anchors.left: mark.visible ? mark.right : parent.left
                    anchors.leftMargin: mark.visible ? Theme.pad / 2 : 0
                    anchors.right: age.left
                    anchors.rightMargin: Theme.pad
                    text: root.entry.summary
                    color: root.ink
                    font.bold: true
                    elide: Text.ElideRight
                }

                PixelText {
                    id: age

                    anchors.right: clear.left
                    anchors.rightMargin: Theme.pad / 2
                    text: root.age
                    color: Theme.muted
                }

                PixelButton {
                    id: clear

                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.fontSize + Theme.pad
                    height: Theme.fontSize + Theme.pad
                    label: "x"
                    onClicked: root.cleared()
                }
            }

            PixelText {
                visible: root.entry.body !== ""
                width: parent.width
                text: root.entry.body
                textFormat: Text.StyledText
                color: root.ink
                linkColor: Theme.accent
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
                onLinkActivated: link => Quickshell.execDetached(["xdg-open", link])
            }

            NotificationActions {
                width: parent.width
                entry: root.entry
                onTriggered: identifier => root.actionTriggered(identifier)
            }
        }
    }
}
