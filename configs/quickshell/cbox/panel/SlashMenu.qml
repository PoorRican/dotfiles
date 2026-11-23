pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.deco

// Completion list for the composer, drawn over the transcript just above it. It
// never takes focus: the composer keeps the keyboard and drives the selection
// with move(); a click reports picked(index).
//
// A quiet card: ink, the secondary line, the highlighted row on a faint accent plate
// with an accent mark at its edge. A skill carries a SKILL tag next to its label so it
// cannot be mistaken for a built-in command; commands and arguments have none.
Item {
    id: root

    // [{ insert, label, description, kind }]; the caller drops stale lists.
    property var items: []
    readonly property alias currentIndex: list.currentIndex

    signal picked(int index)

    function move(delta: int): void {
        list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + delta));
    }

    implicitHeight: list.contentHeight + 12

    onItemsChanged: {
        list.currentIndex = 0;
        list.positionViewAtBeginning();
    }

    CutShape {
        anchors.fill: parent
        cut: Theme.cutSmall
        fillColor: Theme.alpha(Theme.ink, 0.96)
        frame: "secondary"
        lineColor: Theme.edge
    }

    ListView {
        id: list

        anchors.fill: parent
        anchors.margins: 6
        clip: true
        model: root.items
        highlightMoveDuration: 0
        keyNavigationEnabled: false
        boundsBehavior: Flickable.StopAtBounds

        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

        delegate: Item {
            id: entry

            required property var modelData
            required property int index

            readonly property bool isSkill: modelData.kind === "skill"
            readonly property bool current: ListView.isCurrentItem

            width: list.width
            height: 14 + nameText.implicitHeight + (descText.text !== "" ? descText.implicitHeight + 2 : 0)

            CutShape {
                anchors.fill: parent
                stair: true
                cut: 4
                steps: 1
                fillColor: entry.current ? Theme.acc10 : "transparent"
            }

            Rectangle {
                visible: entry.current
                x: 0
                y: 6
                width: 2
                height: entry.height - 12
                color: Theme.accent
            }

            RoleText {
                id: nameText

                x: 14
                y: 7
                width: Math.min(implicitWidth, entry.width - 28 - (tag.visible ? tag.width + 10 : 0))
                elide: Text.ElideRight
                color: entry.isSkill ? Theme.fg : Theme.accT
                text: entry.modelData.label || ""
            }

            // The SKILL tag: a small stair-cut outline in accentDim.
            Item {
                id: tag

                x: nameText.x + nameText.width + 10
                y: nameText.y + Math.round((nameText.implicitHeight - height) / 2)
                visible: entry.isSkill
                width: tagText.implicitWidth + 14
                height: 18

                CutShape {
                    anchors.fill: parent
                    stair: true
                    cut: 4
                    steps: 1
                    frame: "secondary"
                    lineColor: Theme.accentDim
                }

                RoleText {
                    id: tagText

                    x: Math.round((parent.width - inkWidth) / 2)
                    y: Math.round((parent.height - implicitHeight) / 2)
                    role: "caption"
                    color: Theme.accT
                    text: "skill"
                }
            }

            RoleText {
                id: descText

                x: 14
                y: nameText.y + nameText.implicitHeight + 2
                width: entry.width - 28
                role: "note"
                elide: Text.ElideRight
                color: Theme.mutedT
                text: entry.modelData.description || ""
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.picked(entry.index)
            }
        }
    }

    ScrollMark {
        flick: list
        x: root.width - 6
        y: 6
        height: list.height
    }
}
