import QtQuick
import Quickshell
import Quickshell.Widgets
import qs
import qs.deco

// An application's icon: the theme icon `icon` names (or the image file it
// points at), and, until that loads or when there is none, the first letter of
// the application's name on a small plate: the deepest ink, one edge line, the
// letter in Josefin capitals in the accent. The plate is notched like a card once
// it is big enough to carry the cut (the cut is 8 px from 40 px up, 4 px from
// 24 px, square below).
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

    CutShape {
        anchors.fill: parent
        visible: !root.loaded
        cut: root.size >= 40 ? Theme.cutSmall : (root.size >= 24 ? 4 : 0)
        fillColor: Theme.alpha(Theme.ink, 0.70)
        frame: "secondary"
    }

    RoleText {
        anchors.centerIn: parent
        visible: !root.loaded
        role: "label"
        text: root.name.length > 0 ? root.name.charAt(0).toUpperCase() : "?"
        color: Theme.accT
        font.pixelSize: Math.max(8, Math.round(root.size * 0.5))
        // One glyph, centred: no tracking to shift it.
        font.letterSpacing: 0
    }

    IconImage {
        id: image

        anchors.fill: parent
        visible: root.source !== "" && status === Image.Ready
        source: root.source
        mipmap: true
    }
}
