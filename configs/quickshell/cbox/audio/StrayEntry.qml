import QtQuick
import qs
import qs.deco

// A running stream that is not on the default device, with a button that moves it
// there. Moving a stream does not change any default. The line names the
// application and the device it is on; an application that forbids moving its
// stream says so instead of offering the button.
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

    Button {
        id: button

        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        visible: root.movable
        label: "move here"
        marked: root.marked
        onClicked: root.move()
    }

    // The application forbids moving its stream; only it can change device.
    RoleText {
        id: locked

        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.movable
        role: "note"
        text: "app forbids moving"
        color: Theme.mutedT
    }

    RoleText {
        id: app

        x: 20
        y: Math.round(17.5 - implicitHeight / 2)
        width: (root.movable ? button.x : locked.x) - 16 - x
        role: "value"
        text: root.stream === null ? "" : root.stream.appName
        color: root.marked ? Theme.fg : Theme.fg2
        elide: Text.ElideRight
    }

    RoleText {
        x: 20
        y: Math.round(40.25 - implicitHeight / 2)
        width: app.width
        // Jost 13 px: the size of the mockup's second line, one under `note`.
        role: "note"
        font.pixelSize: 13
        text: root.stream === null ? "" : "on " + (root.stream.peer !== null ? root.stream.peer.label : "?")
        color: root.marked ? Theme.fg2 : Theme.mutedT
        elide: Text.ElideMiddle
    }
}
