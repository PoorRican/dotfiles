import QtQuick
import qs
import qs.panel

// A running stream that is not on the default device, with a button that moves it
// there. Moving a stream does not change any default.
AudioEntry {
    id: root

    // An AudioNode: the stream.
    property var stream: null
    // An AudioNode: the default device it can move to.
    property var target: null

    readonly property bool movable: stream !== null && stream.movable

    function move(): void {
        Audio.moveStream(stream, target);
    }

    onClicked: move()
    onActivated: move()

    PixelButton {
        id: button

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: root.movable
        label: "move here"
        marked: root.marked
        onClicked: root.move()
    }

    // The application forbids moving its stream; only it can change device.
    PixelText {
        id: locked

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.movable
        text: "app forbids moving"
        color: Theme.muted
    }

    PixelText {
        anchors.left: parent.left
        anchors.right: root.movable ? button.left : locked.left
        anchors.rightMargin: Theme.pad
        anchors.verticalCenter: parent.verticalCenter
        text: root.stream === null ? "" : root.stream.appName + "  on  " + (root.stream.peer !== null ? root.stream.peer.label : "?")
        color: root.marked ? Theme.accent : Theme.fg
        elide: Text.ElideMiddle
    }
}
