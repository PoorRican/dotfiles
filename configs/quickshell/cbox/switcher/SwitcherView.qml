pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.panel
import qs.windows

// What the switcher shows: a dimmed backdrop (a click on it cancels) and, in
// the middle, a frame with the row of cards, the title and place of the
// highlighted window, and the keys. The row scrolls by whole cards, in one step,
// when there are more windows than fit across the screen.
Item {
    id: root

    required property var switcher

    readonly property int pad: Theme.pad * 2

    // The windows are listed in the order the switcher froze them in.
    readonly property var current: switcher.current

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: 0.7
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.switcher.close()
    }

    Rectangle {
        id: frame

        anchors.centerIn: parent
        width: viewport.width + 2 * root.pad
        height: content.height + 2 * root.pad
        color: Theme.bg
        border.width: Theme.border
        border.color: Theme.accentDim

        // Swallows clicks on the frame so they do not reach the backdrop.
        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: content

            x: root.pad
            y: root.pad
            spacing: Theme.pad

            Item {
                width: viewport.width
                height: Math.max(heading.implicitHeight, position.implicitHeight)

                PixelText {
                    id: heading

                    text: "WINDOWS"
                    color: Theme.accent
                }

                PixelText {
                    id: position

                    anchors.right: parent.right
                    text: (root.switcher.first > 0 ? "\u2039 " + root.switcher.first + "  " : "")
                        + (root.switcher.index + 1) + "/" + root.switcher.count
                        + (root.switcher.first + root.switcher.visibleCards < root.switcher.count
                            ? "  " + (root.switcher.count - root.switcher.first - root.switcher.visibleCards) + " \u203a" : "")
                    color: Theme.muted
                }
            }

            Item {
                id: viewport

                width: root.switcher.visibleCards * (root.switcher.cardWidth + root.switcher.cardGap) - root.switcher.cardGap
                height: root.switcher.cardHeight
                clip: true

                Item {
                    x: -root.switcher.first * (root.switcher.cardWidth + root.switcher.cardGap)
                    height: parent.height

                    Repeater {
                        model: root.switcher.order

                        delegate: SwitcherCard {
                            id: card

                            required property var modelData
                            required property int index

                            x: index * (root.switcher.cardWidth + root.switcher.cardGap)
                            width: root.switcher.cardWidth
                            height: root.switcher.cardHeight
                            win: modelData
                            selected: index === root.switcher.index
                            wanted: index >= root.switcher.first && index < root.switcher.first + root.switcher.visibleCards
                            priority: Math.abs(index - root.switcher.index)

                            onClicked: root.switcher.commitIndex(index)
                        }
                    }
                }
            }

            PixelText {
                width: viewport.width
                text: root.current !== null
                    ? (root.current.title !== "" ? root.current.title : root.current.app.name) + "  \u00b7  " + root.current.app.name
                        + "  \u00b7  " + (root.current.special ? "scratchpad " + root.current.specialName : "workspace " + root.current.wsId)
                    : ""
                color: Theme.fg
                elide: Text.ElideRight
            }

            PixelText {
                width: viewport.width
                text: root.switcher.hold
                    ? "Tab / Shift+Tab step   release Super: switch   Esc: cancel"
                    : "Tab / arrows step   Enter or click: switch   Esc: cancel"
                color: Theme.muted
                elide: Text.ElideRight
            }
        }
    }
}
