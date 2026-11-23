import QtQuick
import qs

// A card: the 8 px cut box that holds a thumbnail and its caption (the switcher), or
// any small group. Plain, it is a faint ink fill with a 1 px edge line; `selected`
// lifts the fill to bgAlt and swaps the line for the primary pair, 2 px accent, 3 px
// gap, 1 px accentDim, from the outer edge (a card has no rim). A card is not free
// floating, so it never carries more than that.
//
//   Card { width: 560; height: 392; selected: true
//       RoleText { role: "label"; x: 20; y: 20; text: "Firefox" } }
//
// The content goes inside `content`'s box, the card's own, in px. `hovered` (set by
// the owner) draws the line in accentDim.
Item {
    id: root

    property bool selected: false
    property bool hovered: false
    property real cut: Theme.cutSmall

    default property alias content: holder.data

    CutShape {
        anchors.fill: parent
        cut: root.cut
        fillColor: root.selected ? Theme.alpha(Theme.bgAlt, 0.55) : Theme.alpha(Theme.ink, 0.70)
        frame: root.selected ? "primary" : "secondary"
        rim: false
        lineColor: root.hovered ? Theme.accentDim : Theme.edge
    }

    Item {
        id: holder

        anchors.fill: parent
    }
}
