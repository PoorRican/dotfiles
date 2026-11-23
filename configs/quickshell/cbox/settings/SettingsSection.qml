import QtQuick
import qs

// One section of the settings drop-down: a title for the tab list, shown again as
// the heading of the page (SettingHeading), and a column of rows (SettingRow
// types, SettingNote). Put the section in
// settings/sections/ and list it in settings/sections/Sections.qml.
//
//   SettingsSection {
//       title: "look"
//       ToggleRow { label: "crt"; value: Settings.crt; onToggled: v => Settings.set("crt", v) }
//   }
//
// The section owns a keyboard cursor over its SettingRow children: Up/Down (k/j)
// move it, Left/Right (h/l) call the marked row's `adjusted`, Enter or Space its
// `activated`.
Item {
    id: root

    // Shown in the section list.
    property string title: ""

    // The rows and notes, in order.
    default property alias content: column.data

    readonly property bool isSettingsSection: true

    // The section is the one on show and the drop-down has the keyboard.
    property bool active: false

    // Index into `rows` of the marked row.
    property int cursor: 0

    // The SettingRow children, top to bottom. Sorted by position, because rows a
    // Repeater makes are created after the static rows that follow it.
    readonly property var rows: Array.prototype.filter.call(column.children, child => child.isSettingRow === true).sort((a, b) => a.y - b.y)

    implicitWidth: column.implicitWidth
    implicitHeight: column.implicitHeight
    width: parent ? parent.width : implicitWidth

    function markRow(row: Item): void {
        const index = rows.indexOf(row);
        if (index >= 0)
            cursor = index;
    }

    function move(delta: int): void {
        if (rows.length > 0)
            cursor = Math.max(0, Math.min(rows.length - 1, cursor + delta));
    }

    // Handles a key event; true when the section took it.
    function handleKey(event: var): bool {
        const row = rows.length > 0 ? rows[Math.min(cursor, rows.length - 1)] : null;
        switch (event.key) {
        case Qt.Key_Up:
        case Qt.Key_K:
            move(-1);
            return true;
        case Qt.Key_Down:
        case Qt.Key_J:
            move(1);
            return true;
        case Qt.Key_Home:
            cursor = 0;
            return true;
        case Qt.Key_End:
            cursor = Math.max(0, rows.length - 1);
            return true;
        case Qt.Key_Left:
        case Qt.Key_H:
            if (row !== null)
                row.adjusted(-1);
            return true;
        case Qt.Key_Right:
        case Qt.Key_L:
            if (row !== null)
                row.adjusted(1);
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            if (row !== null)
                row.activated();
            return true;
        }
        return false;
    }

    Column {
        id: column
        width: parent.width

        // The default property above puts the section's own children after this.
        SettingHeading {
            text: root.title
        }
    }
}
