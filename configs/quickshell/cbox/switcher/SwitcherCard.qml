import QtQuick
import qs
import qs.deco
import qs.windows

// One window in the switcher, drawn like the style board's card (r2 components
// board, section 05): an 8 px notched card with the window's snapshot on a dark
// plate, the application's name in tracked capitals under it, and the title. The
// plate is 2:1 and 20 px from the card's edge, the text 20 px under the plate.
//
// The card draws its own fill and its secondary line. The primary pair of the
// selected card is not here: SwitcherView draws one frame for the whole row and
// slides it from card to card, so this card only lifts its fill, takes its line
// away (the pair replaces it), brightens its name and title and puts an accentDim
// line round the plate. A window that asks for attention takes the urgent line
// and the urgent wash instead of the edge line.
Item {
    id: root

    required property var win

    // The highlighted card.
    property bool selected: false

    // On show now; only these capture.
    property bool wanted: true

    property int priority: 0

    signal clicked

    readonly property int pad: 20
    readonly property bool hovered: mouse.containsMouse
    readonly property bool urgent: root.win.urgent

    // Where the window is: its workspace's number, or the scratchpad's name.
    readonly property string place: root.win.special ? root.win.specialName : String(root.win.wsId)

    // The card's fill, without the selection.
    readonly property color plain: Theme.alpha(Theme.ink, 0.70)

    CutShape {
        anchors.fill: parent
        cut: Theme.cutSmall
        fillColor: root.urgent ? Qt.tint(root.plain, Theme.urg14) : (root.selected ? Theme.alpha(Theme.bgAlt, 0.55) : root.plain)

        Behavior on fillColor {
            ColorAnimation {
                duration: Theme.durBase
            }
        }
    }

    // The secondary line: gone from the selected card, where the pair takes over.
    CutShape {
        anchors.fill: parent
        cut: Theme.cutSmall
        frame: "secondary"
        lineColor: root.urgent ? Theme.urgent : (root.hovered ? Theme.accentDim : Theme.edge)
        opacity: root.selected ? 0 : 1

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durBase
                easing.type: Theme.easeInOut
            }
        }
    }

    // The snapshot plate and its line.
    Item {
        id: plate

        x: root.pad
        y: root.pad
        width: root.width - 2 * root.pad
        height: Math.round(width / 2)

        WindowSnapshot {
            anchors.fill: parent
            win: root.win
            active: root.wanted
            priority: root.priority
            maxWidth: 520
            iconSize: 56
            showTitle: false
        }

        CutShape {
            anchors.fill: parent
            cut: 0
            frame: "secondary"
            lineColor: root.selected ? Theme.accentDim : Theme.edge

            Behavior on lineColor {
                ColorAnimation {
                    duration: Theme.durBase
                }
            }
        }
    }

    // The application's name, and where its window is.
    Item {
        id: caption

        x: root.pad
        y: plate.y + plate.height + 20
        width: plate.width
        height: appName.implicitHeight

        RoleText {
            id: place

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, caption.width * 0.4)
            role: "caption"
            text: root.place
            color: Theme.mutedT
            elide: Text.ElideRight
        }

        RoleText {
            id: appName

            anchors.left: parent.left
            anchors.right: place.left
            anchors.rightMargin: Theme.pad
            role: "heading"
            text: root.win.app.name
            color: root.selected ? Theme.accT : (root.urgent ? Theme.urgT : Theme.fg2)
            elide: Text.ElideRight

            Behavior on color {
                ColorAnimation {
                    duration: Theme.durBase
                }
            }
        }
    }

    RoleText {
        x: root.pad
        y: caption.y + caption.height + 10
        width: plate.width
        role: "subtitle"
        text: root.win.title !== "" ? root.win.title : root.win.app.name
        color: root.selected ? Theme.fg : Theme.fg2
        elide: Text.ElideRight

        Behavior on color {
            ColorAnimation {
                duration: Theme.durBase
            }
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
