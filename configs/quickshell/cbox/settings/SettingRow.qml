import QtQuick
import qs
import qs.deco

// One line of a settings section: the label on the left and a control on the
// right (ToggleRow, ChoiceRow, SliderRow, StepperRow derive from this and fill
// the control area). The row under the keyboard cursor of its section is marked:
// a faint accent fill with a stair cut and a 2 px accent bar on its left, the
// look's one "selected row" idiom.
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

    // The width the label needs, for a row whose control is wide.
    readonly property real labelWidth: labelText.implicitWidth

    // Left (-1) or right (+1) key on the marked row.
    signal adjusted(int direction)
    // Enter or Space on the marked row.
    signal activated
    // A click on the row that no control took.
    signal clicked

    implicitWidth: 440
    implicitHeight: 40

    CutShape {
        anchors.fill: parent
        visible: root.marked
        stair: true
        fillColor: Theme.acc16
    }

    Rectangle {
        visible: root.marked
        x: 0
        y: 6
        width: 2
        height: root.height - 12
        color: Theme.accent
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

    RoleText {
        id: labelText

        anchors.left: parent.left
        anchors.leftMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        role: "value"
        text: root.label
        color: root.marked ? Theme.fg : Theme.fg2
    }

    Item {
        id: holder

        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Math.max(0, parent.width - 170)
    }
}
