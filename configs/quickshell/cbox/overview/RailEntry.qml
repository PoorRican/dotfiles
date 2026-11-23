import QtQuick
import qs
import qs.deco
import qs.windows

// One application on the rail: a small notched card with its icon and name, the
// number key that activates it (the first nine), a diamond when it is running, and
// a chip for each workspace or scratchpad it has windows on.
//
//   dim icon        not running (a pinned application; a click launches it)
//   accentDim line  pinned; also under the pointer
//   primary pair    its windows are highlighted across the tiles (the rail's
//                   selection: the card is lit like a selected card)
//   diamond         running
//
// Left click activates (OverviewState.activateRail); right click pins or unpins.
Item {
    id: root

    // One of Apps.rail().
    required property var entry
    required property int number

    // OverviewState.
    required property var st

    readonly property bool lit: st.highlightKey === entry.key
    readonly property bool hot: mouse.containsMouse

    signal activated
    signal pinToggled

    implicitWidth: 120
    implicitHeight: 112

    CutShape {
        anchors.fill: parent
        cut: Theme.cutSmall
        fillColor: root.lit ? Theme.alpha(Theme.bgAlt, 0.55) : root.hot ? Theme.acc10 : Theme.alpha(Theme.ink, 0.45)

        Behavior on fillColor {
            ColorAnimation {
                duration: Theme.durFast
            }
        }
    }

    // The line: the pair when lit, else the one line, accentDim when pinned or under the pointer.
    CutShape {
        anchors.fill: parent
        cut: Theme.cutSmall
        frame: root.lit ? "primary" : "secondary"
        rim: false
        lineColor: root.hot ? Theme.accentDim : (root.entry.pinned ? Theme.rimQ : Theme.alpha(Theme.edge, 0.7))
    }

    // The key that activates the entry.
    RoleText {
        x: 14
        y: 12
        visible: root.number >= 1 && root.number <= 9
        role: "caption"
        text: String(root.number)
        color: root.lit ? Theme.accT : Theme.mutedT
    }

    // Running.
    DiamondMark {
        visible: root.entry.running
        x: root.width - width - 14
        y: 12
        kind: "solid"
        size: 7
        color: root.lit ? Theme.accent : Theme.accentDim
    }

    AppIcon {
        id: icon

        x: (root.width - width) / 2
        y: 20
        icon: root.entry.icon
        name: root.entry.name
        size: 40
        opacity: root.entry.running ? 1 : 0.45
    }

    RoleText {
        id: caption

        x: 10
        y: icon.y + icon.height + 8
        width: root.width - 20
        horizontalAlignment: Text.AlignHCenter
        role: "caption"
        text: root.entry.name
        color: root.lit ? Theme.accT : root.entry.running ? Theme.fg2 : Theme.mutedT
        elide: Text.ElideRight
    }

    // Where its windows are.
    Flow {
        x: 12
        y: caption.y + caption.implicitHeight + 6
        width: root.width - 24
        spacing: 3
        clip: true
        height: Math.max(0, root.height - y - 8)

        Repeater {
            model: root.entry.badges

            delegate: Rectangle {
                id: badge

                required property var modelData

                width: badgeText.implicitWidth + 10
                height: 16
                color: modelData.special ? Theme.acc16 : Theme.edge

                RoleText {
                    id: badgeText

                    anchors.centerIn: parent
                    role: "caption"
                    text: badge.modelData.label.length > 6 ? badge.modelData.label.slice(0, 5) + "\u2026" : badge.modelData.label
                    color: badge.modelData.special ? Theme.accT : Theme.fg2
                }
            }
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor

        onClicked: event => {
            if (event.button === Qt.RightButton)
                root.pinToggled();
            else
                root.activated();
        }
    }
}
