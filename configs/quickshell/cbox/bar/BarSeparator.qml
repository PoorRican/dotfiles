import QtQuick
import qs
import qs.deco

// A thin "|" between groups of items, like Waybar's custom/separator.
Item {
    implicitWidth: mark.implicitWidth + Theme.pad / 2
    height: parent ? parent.height : Theme.barHeight

    RoleText {
        id: mark
        anchors.centerIn: parent
        text: "|"
        color: Theme.accentDim
    }
}
