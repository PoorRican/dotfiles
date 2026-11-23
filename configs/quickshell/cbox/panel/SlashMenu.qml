pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.deco

// Completion list for the composer, drawn over the transcript just above it. It
// never takes focus: the composer keeps the keyboard and drives the selection
// with move(); a click reports picked(index).
//
// A skill carries a SKILL tag next to its label so it cannot be mistaken for a
// built-in command; commands and arguments have none.
Rectangle {
    id: root

    // [{ insert, label, description, kind }]; the caller drops stale lists.
    property var items: []
    readonly property alias currentIndex: list.currentIndex

    signal picked(int index)

    function move(delta: int): void {
        list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + delta));
    }

    implicitHeight: list.contentHeight + 2 * Theme.border
    color: Theme.bg
    border.width: Theme.border
    border.color: Theme.accent

    onItemsChanged: {
        list.currentIndex = 0;
        list.positionViewAtBeginning();
    }

    ListView {
        id: list

        anchors.fill: parent
        anchors.margins: Theme.border
        clip: true
        model: root.items
        highlightMoveDuration: 0
        keyNavigationEnabled: false
        boundsBehavior: Flickable.StopAtBounds

        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

        delegate: Rectangle {
            id: entry

            required property var modelData
            required property int index

            readonly property int vpad: Math.round(Theme.pad / 2)
            readonly property bool isSkill: modelData.kind === "skill"

            width: list.width
            height: 2 * entry.vpad + nameText.implicitHeight + descText.implicitHeight
            color: ListView.isCurrentItem ? Theme.bgAlt : "transparent"

            RoleText {
                id: nameText
                x: Theme.pad
                y: entry.vpad
                width: Math.min(implicitWidth, entry.width - 2 * Theme.pad - (tag.visible ? tag.width + Theme.pad : 0))
                elide: Text.ElideRight
                color: entry.isSkill ? Theme.fg : Theme.accent
                text: entry.modelData.label || ""
            }

            // Inverse-video tag, like a toggled pre-Lacquer button.
            Rectangle {
                id: tag

                anchors.left: nameText.right
                anchors.leftMargin: Theme.pad
                anchors.verticalCenter: nameText.verticalCenter
                visible: entry.isSkill
                width: tagText.implicitWidth + Theme.pad
                height: tagText.implicitHeight
                color: Theme.accentDim

                RoleText {
                    id: tagText
                    anchors.centerIn: parent
                    color: Theme.bg
                    text: "SKILL"
                }
            }

            RoleText {
                id: descText
                x: Theme.pad
                anchors.top: nameText.bottom
                width: entry.width - 2 * Theme.pad
                elide: Text.ElideRight
                color: Theme.muted
                text: entry.modelData.description || ""
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.picked(entry.index)
            }
        }
    }

    // Thin scroll indicator, like the transcript's.
    Rectangle {
        visible: list.contentHeight > list.height
        x: root.width - Theme.border * 2
        y: Theme.border + list.visibleArea.yPosition * list.height
        width: Theme.border
        height: Math.max(Theme.pad, list.visibleArea.heightRatio * list.height)
        color: Theme.edge
    }
}
