import QtQuick
import qs
import qs.panel
import qs.windows

// The last tile of the scratchpad row. A click asks for a name; Enter creates the
// scratchpad (Hyprland has no such thing until a window is put in it, so the
// shell remembers the name), Esc forgets it. A window dropped on the tile asks
// for the name too, and goes into the new scratchpad.
Item {
    id: root

    // OverviewState.
    required property var st

    // What drops on this tile address.
    readonly property string place: "new"

    readonly property real labelHeight: Theme.fontSize + Theme.pad
    readonly property bool hot: st.dropTarget === place && st.dragging !== ""

    // The last name was refused.
    property bool refused: false

    Connections {
        target: root.st

        function onCreatingChanged(): void {
            if (!root.st.creating)
                return;
            root.refused = false;
            input.text = "";
            // The input is visible only once `creating` has propagated: take the focus after that.
            Qt.callLater(() => {
                if (root.st.creating)
                    input.forceActiveFocus();
            });
        }
    }

    PixelText {
        y: (root.labelHeight - implicitHeight) / 2
        text: "NEW SCRATCHPAD"
        color: root.hot || root.st.creating ? Theme.accent : Theme.accentDim
    }

    Rectangle {
        y: root.labelHeight
        width: root.width
        height: Math.max(1, root.height - root.labelHeight)
        color: root.hot ? Theme.bgAlt : Theme.bg
        border.width: Theme.border
        border.color: root.hot || root.st.creating ? Theme.accent : Theme.edge

        PixelText {
            anchors.centerIn: parent
            visible: !root.st.creating
            text: "+ new scratchpad"
            color: tileMouse.containsMouse || root.hot ? Theme.accent : Theme.muted
        }

        MouseArea {
            id: tileMouse

            anchors.fill: parent
            hoverEnabled: true
            enabled: !root.st.creating
            cursorShape: Qt.PointingHandCursor
            onClicked: root.st.beginCreate("")
        }

        Column {
            anchors.centerIn: parent
            width: parent.width - 2 * Theme.pad
            spacing: Theme.pad / 2
            visible: root.st.creating

            PixelText {
                text: root.st.pendingMove !== "" ? "name for the new scratchpad (the window goes in):" : "name for the new scratchpad:"
                color: Theme.fg
                width: parent.width
                elide: Text.ElideRight
            }

            Rectangle {
                width: parent.width
                height: input.implicitHeight + Theme.pad
                color: Theme.bgAlt
                border.width: Theme.border
                border.color: root.refused ? Theme.urgent : Theme.accent

                TextInput {
                    id: input

                    anchors.fill: parent
                    anchors.margins: Theme.pad / 2
                    color: Theme.fg
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.bg
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    maximumLength: 32
                    clip: true

                    onTextChanged: root.refused = false

                    // Enter is taken here, not left to reach the overview's own Enter (go to the selection).
                    function submit(): void {
                        if (!root.st.finishCreate(text))
                            root.refused = true;
                    }

                    Keys.onReturnPressed: event => {
                        event.accepted = true;
                        submit();
                    }

                    Keys.onEnterPressed: event => {
                        event.accepted = true;
                        submit();
                    }

                    Keys.onEscapePressed: event => {
                        root.st.cancelCreate();
                        event.accepted = true;
                    }
                }
            }

            PixelText {
                width: parent.width
                text: root.refused ? "letters, digits . _ - only" : "Enter: create   Esc: cancel"
                color: root.refused ? Theme.urgent : Theme.muted
                elide: Text.ElideRight
            }
        }
    }
}
