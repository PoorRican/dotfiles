import QtQuick
import qs
import qs.panel

// One line of a settings section: the label on the left and a control on the
// right (ToggleRow, ChoiceRow, SliderRow, StepperRow derive from this and fill
// the control area). The row under the keyboard cursor of its section is marked.
//
// A section's keyboard handling calls `adjusted(direction)` for Left/Right and
// `activated()` for Enter/Space on the marked row; a derived row answers them.
Item {
    id: root

    property string label: ""

    // The control area, right of the label.
    default property alias control: holder.data

    readonly property bool isSettingRow: true

    // The SettingsSection this row sits in.
    readonly property var section: {
        let p = root.parent;
        while (p !== null && p !== undefined && p.isSettingsSection !== true)
            p = p.parent;
        return p ?? null;
    }

    readonly property bool marked: section !== null && section.active && section.rows[section.cursor] === root
    readonly property bool hovered: mouse.containsMouse

    // Left (-1) or right (+1) key on the marked row.
    signal adjusted(int direction)
    // Enter or Space on the marked row.
    signal activated
    // A click on the row that no control took.
    signal clicked

    implicitWidth: 380
    implicitHeight: Theme.fontSize + 2 * Theme.pad + 2

    Rectangle {
        anchors.fill: parent
        color: root.marked ? Theme.bgAlt : "transparent"
        border.width: root.marked ? Theme.border : 0
        border.color: Theme.accentDim
    }

    // Below the control, so a control with its own MouseArea gets the click.
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onEntered: {
            if (root.section !== null)
                root.section.markRow(root);
        }
        onClicked: root.clicked()
    }

    PixelText {
        anchors.left: parent.left
        anchors.leftMargin: Theme.pad
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        color: root.marked ? Theme.accent : Theme.fg
    }

    Item {
        id: holder

        anchors.right: parent.right
        anchors.rightMargin: Theme.pad
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: parent.width - 150
    }
}
