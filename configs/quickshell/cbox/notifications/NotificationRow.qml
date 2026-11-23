pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs
import qs.deco

// One notification in the drawer, a quiet row: a gutter mark (a solid diamond while
// it is unread, a hollow urgent one for a critical notification that was read),
// the summary, its age, the body, the action buttons (while the sender still
// waits) and a clear glyph. The row under the keyboard cursor or the pointer is
// marked the way the look marks a selected row: a faint accent fill with a stair
// cut and a 2 px accent bar on its left. A click on the row runs the default action.
//
// The row is as wide as the drawer's list, which reaches 12 px into the drawer's
// side margins so that the mark has room; the text starts 20 px in.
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

    readonly property bool critical: entry.urgency === NotificationUrgency.Critical
    readonly property bool low: entry.urgency === NotificationUrgency.Low
    // What the sender no longer waits for, and low urgency, are quiet.
    readonly property bool quiet: !entry.live || low

    readonly property color titleColor: root.marked ? Theme.fg
        : (root.critical ? Theme.urgT : (root.quiet ? Theme.mutedT : (root.fresh ? Theme.fg : Theme.fg2)))

    readonly property int textX: 20

    implicitHeight: content.y + content.height + 10
    height: implicitHeight

    Item {
        anchors.fill: parent
        opacity: root.marked ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durFast
                easing.type: Theme.easeOut
            }
        }

        CutShape {
            anchors.fill: parent
            stair: true
            fillColor: Theme.acc16
        }

        Rectangle {
            x: 0
            y: 6
            width: 2
            height: root.height - 12
            color: Theme.accent
        }
    }

    // Under the content, so the buttons and links in it take their own clicks.
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        // Real motion only, so a list that scrolls under a resting pointer keeps the keyboard cursor.
        onPositionChanged: root.entered()
        onClicked: root.activated()
    }

    // The gutter mark, on the first line of the summary.
    DiamondMark {
        visible: root.fresh || root.critical
        x: 8
        y: content.y + Math.round((summary.implicitHeight - height) / 2)
        kind: root.fresh ? "solid" : "hollow"
        size: 7
        color: root.critical ? Theme.urgent : Theme.accent
    }

    Item {
        id: content

        x: root.textX
        y: 10
        width: root.width - root.textX - 12
        height: Math.max(picture.height, column.height)

        NotificationImage {
            id: picture

            entry: root.entry
            size: 32
        }

        Column {
            id: column

            anchors.left: picture.right
            anchors.leftMargin: picture.visible ? 12 : 0
            anchors.right: parent.right
            spacing: 4

            Item {
                width: parent.width
                height: summary.implicitHeight

                RoleText {
                    id: summary

                    anchors.left: parent.left
                    anchors.right: age.left
                    anchors.rightMargin: 12
                    role: "value"
                    text: root.entry.summary
                    color: root.titleColor
                    elide: Text.ElideRight
                }

                RoleText {
                    id: age

                    anchors.right: clear.left
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    role: "note"
                    text: root.age
                    color: Theme.mutedT
                }

                // The clear glyph; its ink ends where the heading rule above it does.
                Item {
                    id: clear

                    anchors.right: parent.right
                    anchors.rightMargin: -6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 24
                    height: 24

                    RoleText {
                        anchors.centerIn: parent
                        role: "icon"
                        font.pixelSize: 12
                        text: "\uf00d"
                        color: clearMouse.containsMouse ? Theme.fg : (root.marked ? Theme.fg2 : Theme.mutedT)
                    }

                    MouseArea {
                        id: clearMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.cleared()
                    }
                }
            }

            RoleText {
                visible: root.entry.body !== ""
                width: parent.width
                role: "note"
                text: root.entry.body
                textFormat: Text.StyledText
                color: root.quiet ? Theme.mutedT : Theme.fg2
                linkColor: Theme.accT
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
                onLinkActivated: link => Quickshell.execDetached(["xdg-open", link])
            }

            NotificationActions {
                width: parent.width
                topPadding: 6
                size: "compact"
                danger: root.critical
                entry: root.entry
                onTriggered: identifier => root.actionTriggered(identifier)
            }
        }
    }
}
