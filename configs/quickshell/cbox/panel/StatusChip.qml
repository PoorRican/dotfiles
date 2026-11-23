import QtQuick
import qs
import qs.deco

// One clickable row of the status block ("MODEL  gpt-5.5  v"): a tracked label, the value
// in the value role and a small chevron, with a faint plate while hovered and a lit one
// while its picker is open. The value is elided when the row is squeezed.
//
// The directory row is the same item with a folder glyph in place of the label and a path
// for the value (`role: "code"`, `tail` the last name, set apart in accent).
Item {
    id: root

    property string label: ""
    property string value: ""
    // A Nerd Font glyph in the label column instead of the label.
    property string glyph: ""
    // The end of the value, in accent: the last directory of a path.
    property string tail: ""
    property string role: "value"
    // How a value too long for the row is cut.
    property int elideMode: Text.ElideRight
    property bool toggled: false
    // The label column; the status block sets the same width on every row.
    property int labelWidth: 104

    signal clicked

    readonly property bool hot: root.enabled && mouse.containsMouse

    implicitHeight: 26
    implicitWidth: root.labelWidth + valueText.implicitWidth + tailText.implicitWidth + 24

    CutShape {
        x: -10
        width: root.width + 20
        height: root.height
        stair: true
        cut: 4
        steps: 1
        fillColor: root.toggled ? Theme.acc16 : (root.hot ? Theme.acc10 : "transparent")

        Behavior on fillColor {
            ColorAnimation { duration: Theme.durFast }
        }
    }

    RoleText {
        id: labelText

        anchors.verticalCenter: parent.verticalCenter
        visible: root.glyph === ""
        role: "label"
        color: Theme.mutedT
        text: root.label
    }

    Icon {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.glyph !== ""
        size: 15
        glyph: root.glyph
        color: root.toggled || root.hot ? Theme.accT : Theme.accentDim
    }

    RoleText {
        id: valueText

        x: root.labelWidth
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, Math.max(0, root.width - root.labelWidth - 22 - tailText.implicitWidth))
        role: root.role
        elide: root.elideMode
        color: !root.enabled ? Theme.mutedT : (root.toggled || root.hot ? Theme.accT : Theme.fg)
        text: root.value
    }

    RoleText {
        id: tailText

        anchors.left: valueText.right
        anchors.verticalCenter: parent.verticalCenter
        role: root.role
        color: root.enabled ? Theme.accT : Theme.mutedT
        text: root.tail
    }

    Icon {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        size: 14
        glyph: root.toggled ? "\uf106" : "\uf107"
        color: !root.enabled ? Theme.mutedT : (root.toggled || root.hot ? Theme.accT : Theme.mutedT)
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        anchors.leftMargin: -10
        anchors.rightMargin: -10
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
