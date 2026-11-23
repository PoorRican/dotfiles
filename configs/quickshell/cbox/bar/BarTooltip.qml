pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.crt
import qs.deco

// The tooltip of a bar item (BarItem makes one): a small glass card beneath
// `owner`, shown after the pointer rested on it for `delay` ms. It fades in and out,
// eased (Theme.dur*); with the CRT look on it is the CRT surface's warm-up and
// ghost instead.
//
// The popup is larger than the card by the card's shadow margins on its sides and
// below it (not above: the bar's own shadow lies there) and takes no pointer events
// (empty input mask). It starts below the bar, never over an item, so it cannot
// come between the pointer and what it points at: a popup under the pointer takes
// the pointer away from the bar and the tooltip would flicker.
PopupWindow {
    id: root

    // The item the popup hangs beneath.
    property Item owner: null
    property string text: ""
    // The pointer is on the owner and nothing else is in the way.
    property bool wanted: false
    property int delay: 450

    property bool armed: false
    // The text last shown, so a ghost keeps its words when `text` empties.
    property string _shownText: ""

    // The card, in px, and the room between it and the owner.
    readonly property int cardWidth: Math.ceil(label.implicitWidth) + 2 * 14
    readonly property int cardHeight: Math.ceil(label.implicitHeight) + 2 * 9
    readonly property int gap: 6

    // The owner's top and the card's top, in the bar window's pixels.
    readonly property real ownerTop: owner !== null ? owner.mapToItem(null, 0, 0).y : 0
    readonly property real below: (owner !== null ? Math.max(owner.mapToItem(null, 0, owner.height).y, Theme.barHeight) : Theme.barHeight) + gap

    // 0..1, the eased presence of the card.
    property real appear: armed && owner !== null ? 1 : 0

    Behavior on appear {
        NumberAnimation {
            duration: Theme.durBase
            easing.type: Theme.easeOut
        }
    }

    onWantedChanged: {
        if (wanted) {
            arm.restart();
        } else {
            arm.stop();
            armed = false;
        }
    }

    onTextChanged: {
        if (text !== "")
            _shownText = text;
    }

    onOwnerChanged: {
        if (visible)
            anchor.updateAnchor();
    }

    Timer {
        id: arm
        interval: root.delay
        onTriggered: root.armed = root.wanted
    }

    visible: (armed && owner !== null) || appear > 0 || crt.alive
    anchor.item: root.owner
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.adjustment: PopupAdjustment.SlideX
    // The card's top edge is the popup's: `gap` px under the owner, or under the bar
    // when the owner is shorter than it (a workspace cell).
    anchor.rect.x: 0
    anchor.rect.y: root.below - root.ownerTop
    anchor.rect.width: owner !== null ? owner.width : 0
    anchor.rect.height: 0
    implicitWidth: card.width + card.marginLeft + card.marginRight
    implicitHeight: card.height + card.marginBottom
    color: "transparent"
    mask: Region {}

    CrtSurface {
        id: crt

        anchors.fill: parent
        shown: Theme.crt ? root.armed && root.owner !== null : (root.armed && root.owner !== null) || root.appear > 0

        GlassSheet {
            id: card

            x: card.marginLeft
            y: 0
            width: root.cardWidth
            height: root.cardHeight
            opacity: Theme.crt ? 1 : root.appear
            elevation: 1
            // The compositor does not blur an xdg popup (only layer surfaces), so the tint is
            // denser than a sheet's: the text behind must not show through.
            tint: Theme.alpha(Theme.ink, 0.94)
            cut: Theme.cutSmall
            frame: "secondary"
            lit: "left"

            RoleText {
                id: label

                anchors.centerIn: parent
                role: "note"
                text: root.text !== "" ? root.text : root._shownText
                color: Theme.fg2
            }
        }
    }
}
