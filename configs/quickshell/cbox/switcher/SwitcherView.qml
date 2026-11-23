pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.deco
import qs.windows

// What the switcher shows: one sheet of glass over the windows, lit on its top
// edge, with the primary pair (it floats free and takes the keyboard), holding one
// row of notched cards. The windows behind stay as they are, not dimmed; a click
// anywhere outside the sheet cancels.
//
// The row scrolls by whole cards when there are more windows than fit across the
// screen, and the selection frame (the primary pair of the highlighted card) slides
// from card to card in the same time, so the two together keep the frame where
// the selection is. When cards are out of view a caption under the row says
// how many, and which one this is.
//
// The sheet comes in with `presence` 0 to 1: it fades and rises a few pixels.
Item {
    id: root

    required property var switcher

    // How far the sheet has come in; Switcher animates it.
    property real presence: 1

    readonly property real stride: switcher.cardWidth + switcher.cardGap
    readonly property bool overflowing: switcher.count > switcher.visibleCards

    // The caption's strip under the row, only when cards are out of view.
    readonly property int stripHeight: overflowing ? 28 : 0

    // How far the sheet rises while it comes in, px.
    readonly property int rise: 12

    MouseArea {
        anchors.fill: parent
        onClicked: root.switcher.close()
    }

    GlassSheet {
        id: sheet

        width: viewport.width + 2 * root.switcher.sheetPad
        height: root.switcher.cardHeight + 2 * root.switcher.sheetPad + root.stripHeight
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2 + (1 - root.presence) * root.rise)
        opacity: root.presence
        elevation: 2
        frame: "primary"
        lit: "top"

        // Swallows clicks on the sheet so they do not reach the backdrop.
        MouseArea {
            anchors.fill: parent
        }

        Item {
            id: viewport

            x: root.switcher.sheetPad
            y: root.switcher.sheetPad
            width: root.switcher.visibleCards * root.stride - root.switcher.cardGap
            height: root.switcher.cardHeight
            clip: true

            Item {
                id: strip

                x: -root.switcher.first * root.stride
                height: parent.height

                Behavior on x {
                    NumberAnimation {
                        duration: Theme.durBase
                        easing.type: Theme.easeInOut
                    }
                }

                Repeater {
                    model: root.switcher.order

                    delegate: SwitcherCard {
                        id: card

                        required property var modelData
                        required property int index

                        x: index * root.stride
                        width: root.switcher.cardWidth
                        height: root.switcher.cardHeight
                        win: modelData
                        selected: index === root.switcher.index
                        wanted: index >= root.switcher.first && index < root.switcher.first + root.switcher.visibleCards
                        priority: Math.abs(index - root.switcher.index)

                        onClicked: root.switcher.commitIndex(index)
                    }
                }

                // The selection frame: the primary pair, one px nearer the edge than a
                // sheet's because a card has no rim. It lies over the cards and slides.
                CutShape {
                    id: selection

                    x: root.switcher.index * root.stride
                    width: root.switcher.cardWidth
                    height: root.switcher.cardHeight
                    cut: Theme.cutSmall
                    frame: "primary"
                    rim: false
                    visible: root.switcher.count > 0

                    Behavior on x {
                        NumberAnimation {
                            duration: Theme.durBase
                            easing.type: Theme.easeInOut
                        }
                    }
                }
            }
        }

        // More windows than fit: how many are out of view on each side, and which one this is.
        RoleText {
            x: 0
            y: viewport.y + viewport.height + 16
            width: sheet.width
            visible: root.overflowing
            horizontalAlignment: Text.AlignHCenter
            role: "label"
            color: Theme.mutedT
            text: (root.switcher.first > 0 ? "\u2039 " + root.switcher.first + "     " : "")
                + (root.switcher.index + 1) + " / " + root.switcher.count
                + (root.switcher.first + root.switcher.visibleCards < root.switcher.count
                    ? "     " + (root.switcher.count - root.switcher.first - root.switcher.visibleCards) + " \u203a" : "")
        }
    }
}
