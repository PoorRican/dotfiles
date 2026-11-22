import QtQuick
import qs

// Square 8-bit button: a flat box with a hard border. `toggled` shows inverse
// video (accent fill), used for the pin button. `marked` is the keyboard
// cursor of a card that drives its buttons by key: a bright border.
Item {
    id: root

    property string label: ""
    property bool toggled: false
    property bool danger: false
    property bool marked: false

    signal clicked

    implicitWidth: caption.implicitWidth + 2 * Theme.pad
    implicitHeight: Theme.fontSize + Theme.pad + 2 * Theme.border

    readonly property bool hot: root.enabled && mouse.containsMouse
    readonly property color tone: danger ? Theme.urgent : Theme.accent

    Rectangle {
        anchors.fill: parent
        color: root.toggled ? root.tone : (mouse.pressed && root.enabled ? Theme.edge : (root.hot || root.marked ? Theme.bgAlt : "transparent"))
        border.width: Theme.border
        border.color: !root.enabled ? Theme.edge : (root.marked ? Theme.fg : (root.hot || root.toggled || root.danger ? root.tone : Theme.edge))
    }

    PixelText {
        id: caption
        anchors.centerIn: parent
        text: root.label
        color: !root.enabled ? Theme.muted : (root.toggled ? Theme.bg : (root.hot || root.marked || root.danger ? root.tone : Theme.fg))
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
