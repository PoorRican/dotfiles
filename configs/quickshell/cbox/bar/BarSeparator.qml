import QtQuick
import qs
import qs.panel

// A thin "|" between groups of items, like Waybar's custom/separator.
Item {
    implicitWidth: mark.implicitWidth + Theme.pad / 2
    height: parent ? parent.height : Theme.barHeight

    PixelText {
        id: mark
        anchors.centerIn: parent
        text: "|"
        color: Theme.accentDim
    }
}
