pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Mpris
import qs
import qs.bar
import qs.dropdown
import qs.media
import qs.panel

// What plays, as Waybar's mpris module showed it: a glyph for the state and
// "title · artist", truncated to fit. The accent colour while it plays, normal
// text while it is paused or stopped. Hidden while there is no player.
//
//   left click      play/pause
//   middle click    previous track
//   right click     next track
//   the caret       opens the media drop-down (details, position, buttons and the
//                   list of players); so does `quickshell ipc -c cbox call
//                   dropdown toggle media`
//
// The player is whichever one MediaPlayers.active names: the one the user chose
// in the drop-down, else the one that plays. A left click on the label cannot
// open the drop-down (it is play/pause), so the item sets none of the
// BarItem.dropDown machinery and draws its two parts itself, as the tray does.
BarItem {
    id: root

    readonly property MprisPlayer player: MediaPlayers.active
    readonly property bool playing: player !== null && player.playbackState === MprisPlaybackState.Playing

    // The label never grows past this; longer text is cut with "…".
    readonly property real maxTextWidth: Math.max(120, Math.min(560, Window.width * 0.25))

    // The part under the pointer, or null.
    property Item hoveredPart: null

    interactive: false
    padding: 0
    visible: player !== null
    textColor: playing ? Theme.accent : Theme.fg

    tooltipOwner: hoveredPart !== null ? hoveredPart : root
    tooltipWanted: hoveredPart !== null
    tooltip: {
        if (player === null)
            return "";
        if (hoveredPart === caretCell)
            return "media";
        const lines = [player.trackTitle !== "" ? player.trackTitle : player.identity];
        if (player.trackArtist !== "")
            lines.push(player.trackArtist);
        if (player.trackAlbum !== "")
            lines.push(player.trackAlbum);
        lines.push(player.identity + " · " + MediaPlayers.stateOf(player));
        lines.push("click play/pause · middle previous · right next");
        return lines.join("\n");
    }

    function _hover(part: Item, inside: bool): void {
        if (inside)
            hoveredPart = part;
        else if (hoveredPart === part)
            hoveredPart = null;
    }

    // A player that vanishes under the pointer leaves no hover event behind.
    onVisibleChanged: {
        if (!visible)
            hoveredPart = null;
    }

    DropDown {
        id: dropDown

        name: "media"
        anchorItem: dropAnchor
        implicitWidth: view.implicitWidth + 2 * Theme.border
        implicitHeight: view.implicitHeight + 2 * Theme.border
        focusItem: view

        MediaView {
            id: view

            anchors.fill: parent
            opened: dropDown.opened
        }
    }

    Row {
        // ---- glyph and label: click plays and pauses ---------------------------------
        Item {
            id: labelCell

            readonly property color tone: labelMouse.containsMouse ? Theme.accent : root.textColor

            width: labelRow.implicitWidth + 2 * Theme.pad
            height: Theme.barHeight - Theme.border

            Rectangle {
                anchors.fill: parent
                color: labelMouse.containsMouse ? Theme.bgAlt : "transparent"
            }

            // A drop-down lines up with an edge of its anchor, so the anchor is
            // an invisible item as wide as the drop-down, centred on this item.
            Item {
                id: dropAnchor

                x: (root.width - dropDown.implicitWidth) / 2
                width: dropDown.implicitWidth
                height: 1
            }

            Row {
                id: labelRow

                anchors.centerIn: parent
                spacing: Theme.pad

                PixelText {
                    text: MediaPlayers.glyphOf(root.player)
                    color: labelCell.tone
                }

                PixelText {
                    width: Math.min(implicitWidth, root.maxTextWidth)
                    elide: Text.ElideRight
                    text: MediaPlayers.summary(root.player)
                    color: labelCell.tone
                }
            }

            MouseArea {
                id: labelMouse

                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor

                onContainsMouseChanged: root._hover(labelCell, containsMouse)

                onClicked: event => {
                    if (event.button === Qt.LeftButton)
                        MediaPlayers.toggle();
                    else if (event.button === Qt.MiddleButton)
                        MediaPlayers.previous();
                    else
                        MediaPlayers.next();
                }
            }
        }

        // ---- the caret: opens the drop-down --------------------------------------------
        Item {
            id: caretCell

            readonly property color tone: dropDown.opened ? Theme.bg : (caretMouse.containsMouse ? Theme.accent : Theme.muted)

            width: caret.implicitWidth + 2 * Theme.pad
            height: Theme.barHeight - Theme.border

            Rectangle {
                anchors.fill: parent
                color: dropDown.opened ? Theme.accent : (caretMouse.containsMouse ? Theme.bgAlt : "transparent")
            }

            PixelText {
                id: caret

                anchors.centerIn: parent
                text: MediaPlayers.glyphCaret
                color: caretCell.tone
            }

            MouseArea {
                id: caretMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onContainsMouseChanged: root._hover(caretCell, containsMouse)
                onClicked: dropDown.pointerToggle()
            }
        }
    }
}
