import QtQuick
import qs
import qs.deco
import qs.windows

// The last tile of the scratchpad row. A click asks for a name; Enter creates the
// scratchpad (Hyprland has no such thing until a window is put in it, so the
// shell remembers the name), Esc forgets it. A window dropped on the tile asks
// for the name too, and goes into the new scratchpad.
//
// It is a card like the other tiles, but quieter: a plus and the words, in the
// muted type. Dragged over, it lifts like a tile that will take the window. The
// prompt is a recessed field with the accent line (the urgent line when the name
// was refused).
Item {
    id: root

    // OverviewState.
    required property var st

    // What drops on this tile address.
    readonly property string place: "new"

    readonly property bool hot: st.dropTarget === place && st.dragging !== ""
    readonly property bool hovered: tileMouse.containsMouse && !st.creating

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

    CutShape {
        anchors.fill: parent
        cut: Theme.cutSmall
        fillColor: root.hot ? Theme.alpha(Theme.bgAlt, 0.55) : Theme.alpha(Theme.ink, 0.45)

        Behavior on fillColor {
            ColorAnimation {
                duration: Theme.durFast
            }
        }
    }

    CutShape {
        anchors.fill: parent
        cut: Theme.cutSmall
        frame: "secondary"
        lineColor: root.hot ? Theme.accent
            : root.hovered || root.st.creating ? Theme.accentDim
            : Theme.alpha(Theme.edge, 0.6)

        Behavior on lineColor {
            ColorAnimation {
                duration: Theme.durFast
            }
        }
    }

    MouseArea {
        id: tileMouse

        anchors.fill: parent
        hoverEnabled: true
        enabled: !root.st.creating
        cursorShape: Qt.PointingHandCursor
        onClicked: root.st.beginCreate("")
    }

    // At rest: a plus and the words.
    Column {
        anchors.centerIn: parent
        visible: !root.st.creating
        spacing: Theme.pad

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            glyph: "\uf067"
            size: 22
            color: root.hot || root.hovered ? Theme.accT : Theme.mutedT
        }

        RoleText {
            anchors.horizontalCenter: parent.horizontalCenter
            role: "label"
            text: "new scratchpad"
            color: root.hot || root.hovered ? Theme.accT : Theme.mutedT
        }
    }

    // The name prompt.
    Column {
        anchors.centerIn: parent
        width: parent.width - 32
        spacing: 10
        visible: root.st.creating

        RoleText {
            width: parent.width
            role: "note"
            text: root.st.pendingMove !== "" ? "Name for the new scratchpad (the window goes in)" : "Name for the new scratchpad"
            color: Theme.fg2
            elide: Text.ElideRight
        }

        Item {
            width: parent.width
            height: 40

            CutShape {
                anchors.fill: parent
                cut: Theme.cutSmall
                fillColor: Theme.ink
                frame: "secondary"
                lineColor: root.refused ? Theme.urgent : Theme.accent
            }

            TextInput {
                id: input

                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.fg
                selectionColor: Theme.accent
                selectedTextColor: Theme.bg
                font.family: Theme.roles.value.family
                font.pixelSize: Theme.roles.value.size
                font.weight: Theme.roles.value.weight
                font.letterSpacing: Theme.roles.value.spacing * Theme.roles.value.size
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

        RoleText {
            width: parent.width
            role: "caption"
            text: root.refused ? "letters, digits . _ - only" : "Enter: create   Esc: cancel"
            color: root.refused ? Theme.urgT : Theme.mutedT
            elide: Text.ElideRight
        }
    }
}
