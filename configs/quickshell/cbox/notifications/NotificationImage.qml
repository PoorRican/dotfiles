import QtQuick
import qs

// The picture of a notification: the sender's image, else its application icon.
// Takes no room when there is neither (or the file did not load).
Item {
    id: root

    required property var entry

    property int size: 32

    readonly property string source: entry.image !== "" ? entry.image : entry.appIcon

    visible: icon.status === Image.Ready
    width: visible ? size : 0
    height: size

    Image {
        id: icon

        anchors.fill: parent
        source: root.source
        sourceSize: Qt.size(root.size, root.size)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
    }
}
