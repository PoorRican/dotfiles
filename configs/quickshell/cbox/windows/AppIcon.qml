import QtQuick
import Quickshell
import Quickshell.Widgets
import qs
import qs.panel

// An application's icon: the theme icon `icon` names (or the image file it
// points at), and, until that loads or when there is none, the first letter of
// the application's name on a square.
Item {
    id: root

    // Icon name from a desktop entry, or an absolute path.
    property string icon: ""

    // The application's name; its first letter is the fallback.
    property string name: ""

    property int size: 24

    implicitWidth: size
    implicitHeight: size

    readonly property string source: root.icon === "" ? ""
        : root.icon.startsWith("/") ? "file://" + root.icon
        : Quickshell.iconPath(root.icon, true)

    readonly property bool loaded: image.visible

    Rectangle {
        anchors.fill: parent
        visible: !root.loaded
        color: Theme.bgAlt
        border.width: 1
        border.color: Theme.edge

        PixelText {
            anchors.centerIn: parent
            text: root.name.length > 0 ? root.name.charAt(0).toUpperCase() : "?"
            color: Theme.accent
            font.pixelSize: Math.max(8, Math.round(root.size * 0.5))
        }
    }

    IconImage {
        id: image

        anchors.fill: parent
        visible: root.source !== "" && status === Image.Ready
        source: root.source
        mipmap: true
    }
}
