import QtQuick
import qs
import qs.bar
import qs.deco
import qs.dropdown
import qs.settings.sections

// A gear at the right end of the bar; it opens the settings drop-down. What is
// in the drop-down is listed in settings/sections/Sections.qml.
BarItem {
    id: root

    paddingLeft: 8

    tooltip: "settings"

    Icon {
        glyph: "\uf013"
        size: 17
        color: root.tone
    }

    dropDown: DropDown {
        id: settings

        name: "settings"
        implicitWidth: sections.implicitWidth
        implicitHeight: sections.implicitHeight
        focusItem: sections

        Sections {
            id: sections

            anchors.fill: parent
            opened: settings.opened
            maxBodyHeight: Math.round((Desktop.screen !== null ? Desktop.screen.height : 1000) * 0.7)
        }
    }
}
