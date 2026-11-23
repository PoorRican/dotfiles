import QtQuick
import qs
import qs.deco

// A compact, clickable "label value v" box for the status area, drawn like the
// shell's pre-Lacquer buttons: flat, hard border, inverse video while its picker
// is open. The value is elided when the box is squeezed.
Item {
    id: root

    property string label: ""
    property string value: ""
    property bool toggled: false

    signal clicked

    readonly property bool hot: root.enabled && mouse.containsMouse

    implicitWidth: 2 * Theme.pad + labelText.implicitWidth + valueText.implicitWidth
        + arrowText.implicitWidth + 2 * Theme.pad
    implicitHeight: Theme.fontSize + Theme.pad + 2 * Theme.border

    Rectangle {
        anchors.fill: parent
        color: root.toggled ? Theme.accent : (mouse.pressed && root.enabled ? Theme.edge : (root.hot ? Theme.bg : "transparent"))
        border.width: Theme.border
        border.color: !root.enabled ? Theme.edge : (root.hot || root.toggled ? Theme.accent : Theme.edge)
    }

    RoleText {
        id: labelText
        anchors.left: parent.left
        anchors.leftMargin: Theme.pad
        anchors.verticalCenter: parent.verticalCenter
        color: root.toggled ? Theme.bg : Theme.muted
        text: root.label
    }

    RoleText {
        id: arrowText
        anchors.right: parent.right
        anchors.rightMargin: Theme.pad
        anchors.verticalCenter: parent.verticalCenter
        color: root.toggled ? Theme.bg : (root.enabled ? Theme.accentDim : Theme.muted)
        text: "\u25be"
    }

    RoleText {
        id: valueText
        anchors.left: labelText.right
        anchors.leftMargin: Theme.pad
        anchors.right: arrowText.left
        anchors.rightMargin: Theme.pad
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        color: root.toggled ? Theme.bg : (root.enabled ? Theme.fg : Theme.muted)
        text: root.value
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
