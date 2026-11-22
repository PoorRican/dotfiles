import QtQuick
import qs
import qs.bar
import qs.dropdown
import qs.settings.sections

// A gear at the right end of the bar; it opens the settings drop-down. What is
// in the drop-down is listed in settings/sections/Sections.qml.
BarItem {
    id: root

    text: "\uf013"
    tooltip: "settings"

    dropDown: DropDown {
        id: settings

        name: "settings"
        align: Qt.AlignRight
        implicitWidth: sections.implicitWidth + 2 * Theme.border
        implicitHeight: sections.implicitHeight + 2 * Theme.border
        focusItem: sections

        Sections {
            id: sections

            anchors.fill: parent
            opened: settings.opened
            maxBodyHeight: Math.round((Desktop.screen !== null ? Desktop.screen.height : 1000) * 0.7)
        }
    }
}
