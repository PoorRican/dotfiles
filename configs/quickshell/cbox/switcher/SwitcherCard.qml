import QtQuick
import qs
import qs.panel
import qs.windows

// One window in the switcher: its snapshot (or its icon, when the compositor
// gave none), then its application icon, title and place.
Item {
    id: root

    required property var win

    // The highlighted card.
    property bool selected: false

    // On show now; only these capture.
    property bool wanted: true

    property int priority: 0

    signal clicked

    readonly property int pad: Theme.border + 4

    Rectangle {
        anchors.fill: parent
        color: root.selected ? Theme.bgAlt : Theme.bg
        border.width: Theme.border
        border.color: root.selected ? Theme.accent : Theme.edge
    }

    WindowSnapshot {
        id: snapshot

        x: root.pad
        y: root.pad
        width: root.width - 2 * root.pad
        height: root.height - 2 * root.pad - footer.height - Theme.pad / 2
        win: root.win
        active: root.wanted
        priority: root.priority
        maxWidth: 480
        iconSize: 48
    }

    Item {
        id: footer

        x: root.pad
        y: root.height - root.pad - height
        width: root.width - 2 * root.pad
        height: Math.max(label.implicitHeight, 20)

        AppIcon {
            id: icon

            anchors.verticalCenter: parent.verticalCenter
            icon: root.win.app.icon
            name: root.win.app.name
            size: 20
        }

        // Where the window is: a workspace number, or the scratchpad's name.
        PixelText {
            id: place

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.win.special ? root.win.specialName : String(root.win.wsId)
            color: root.win.special ? Theme.accentDim : Theme.muted
        }

        PixelText {
            id: label

            anchors.left: icon.right
            anchors.leftMargin: Theme.pad / 2
            anchors.right: place.left
            anchors.rightMargin: Theme.pad / 2
            anchors.verticalCenter: parent.verticalCenter
            text: root.win.title !== "" ? root.win.title : root.win.app.name
            color: root.selected ? Theme.accent : Theme.fg
            elide: Text.ElideRight
        }
    }

    // Urgent windows carry a dark-on-urgent corner mark.
    Rectangle {
        visible: root.win.urgent
        x: root.width - width - root.pad
        y: root.pad
        width: Theme.fontSize
        height: width
        color: Theme.urgent
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
