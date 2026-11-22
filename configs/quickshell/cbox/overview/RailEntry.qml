import QtQuick
import qs
import qs.panel
import qs.windows

// One application on the rail: its icon, name, the number key that activates it
// (the first nine), and a badge for each workspace or scratchpad it has windows on.
//
//   dim icon       not running (a pinned application; a click launches it)
//   accent border  its windows are highlighted across the tiles
//   dim border     pinned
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

    implicitWidth: 96
    implicitHeight: 104

    Rectangle {
        anchors.fill: parent
        color: root.lit ? Theme.bgAlt : root.hot ? Theme.bgAlt : "transparent"
        border.width: Theme.border
        border.color: root.lit ? Theme.accent : root.hot ? Theme.fg : root.entry.pinned ? Theme.accentDim : Theme.edge
    }

    // The key that activates the entry.
    PixelText {
        x: Theme.pad / 2
        y: Theme.pad / 2 - 2
        visible: root.number >= 1 && root.number <= 9
        text: String(root.number)
        color: Theme.muted
        font.pixelSize: Theme.fontSize - 2
    }

    // Running.
    Rectangle {
        visible: root.entry.running
        x: root.width - width - Theme.pad / 2 - 2
        y: Theme.pad / 2
        width: 6
        height: 6
        color: Theme.accent
    }

    AppIcon {
        id: icon

        x: (root.width - width) / 2
        y: Theme.pad
        icon: root.entry.icon
        name: root.entry.name
        size: 40
        opacity: root.entry.running ? 1 : 0.45
    }

    PixelText {
        id: caption

        x: Theme.pad / 2
        y: icon.y + icon.height + 2
        width: root.width - Theme.pad
        horizontalAlignment: Text.AlignHCenter
        text: root.entry.name
        color: root.entry.running ? Theme.fg : Theme.muted
        font.pixelSize: Theme.fontSize - 2
        elide: Text.ElideRight
    }

    // Where its windows are.
    Flow {
        x: Theme.pad / 2
        y: caption.y + caption.implicitHeight + 2
        width: root.width - Theme.pad
        spacing: 2
        clip: true
        height: root.height - y - 3

        Repeater {
            model: root.entry.badges

            delegate: Rectangle {
                id: badge

                required property var modelData

                width: badgeText.implicitWidth + 6
                height: badgeText.implicitHeight + 1
                color: modelData.special ? Theme.accentDim : Theme.edge

                PixelText {
                    id: badgeText

                    anchors.centerIn: parent
                    text: badge.modelData.label.length > 6 ? badge.modelData.label.slice(0, 5) + "\u2026" : badge.modelData.label
                    color: Theme.bg
                    font.pixelSize: Theme.fontSize - 3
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
