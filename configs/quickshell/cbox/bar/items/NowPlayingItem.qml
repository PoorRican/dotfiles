pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Mpris
import qs
import qs.bar
import qs.dropdown
import qs.media
import qs.deco

// What plays: a stair-cut box with the glyph of the player's state, and the artist,
// a dot and the title, truncated to fit (as the mockup draws it). Hidden while
// there is no player.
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
// BarItem.dropDown machinery and draws its two parts itself, as the tray does; each
// part has its own plate.
BarItem {
    id: root

    readonly property MprisPlayer player: MediaPlayers.active
    readonly property bool playing: player !== null && player.playbackState === MprisPlaybackState.Playing
    readonly property bool stopped: player !== null && player.playbackState === MprisPlaybackState.Stopped

    // The label never grows past this; longer text is cut with "…".
    readonly property real maxTextWidth: Math.max(120, Math.min(560, Window.width * 0.25))

    // The part under the pointer, or null.
    property Item hoveredPart: null

    interactive: false
    plate: false
    padding: 0
    visible: player !== null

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
        anchorItem: root
        implicitWidth: view.implicitWidth
        implicitHeight: view.implicitHeight
        focusItem: view

        MediaView {
            id: view

            anchors.fill: parent
            opened: dropDown.opened
        }
    }

    Row {
        spacing: 0

        // ---- glyph and label: click plays and pauses ---------------------------------
        Item {
            id: labelCell

            width: 12 + stateBox.width + 14 + titleRow.width + 8
            height: Theme.barHeight

            BarPlate {
                anchors.fill: parent
                hovered: labelMouse.containsMouse
            }

            // The player's state, in a stair-cut box with a dimmed-accent line.
            Item {
                id: stateBox

                x: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 28

                CutShape {
                    anchors.fill: parent
                    stair: true
                    frame: "secondary"
                    lineColor: root.stopped ? Theme.edge : Theme.accentDim
                }

                Icon {
                    anchors.centerIn: parent
                    glyph: MediaPlayers.glyphOf(root.player)
                    size: 11
                    color: root.stopped ? Theme.mutedT : (labelMouse.containsMouse ? Theme.accent : Theme.accT)
                }
            }

            // "Artist · Title" in at most maxTextWidth: the title is cut first, but the artist is cut too once it takes more than
            // half of what is left of the room, so that a long artist cannot push the title out.
            Row {
                id: titleRow

                x: 12 + stateBox.width + 14
                anchors.verticalCenter: parent.verticalCenter

                readonly property bool both: root.player !== null && root.player.trackTitle !== "" && root.player.trackArtist !== ""

                readonly property real budget: root.maxTextWidth - (titleRow.both ? 32 : 0)

                RoleText {
                    id: artist

                    anchors.verticalCenter: parent.verticalCenter
                    visible: titleRow.both
                    width: Math.min(implicitWidth, Math.max(titleRow.budget - title.implicitWidth, titleRow.budget / 2))
                    elide: Text.ElideRight
                    role: "value"
                    text: root.player !== null ? root.player.trackArtist : ""
                    color: Theme.fg2
                }

                RoleText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: titleRow.both
                    role: "value"
                    leftPadding: 8
                    rightPadding: 8
                    text: "\u00b7"
                    color: Theme.accentDim
                }

                RoleText {
                    id: title

                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, Math.max(60, titleRow.budget - (titleRow.both ? artist.width : 0)))
                    elide: Text.ElideRight
                    role: "value"
                    text: root.player === null ? ""
                        : root.player.trackTitle !== "" ? root.player.trackTitle
                        : root.player.identity
                    color: Theme.fg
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

            width: 12 + 12 + 12
            height: Theme.barHeight

            BarPlate {
                anchors.fill: parent
                hovered: caretMouse.containsMouse
                active: dropDown.opened
            }

            Icon {
                anchors.centerIn: parent
                glyph: MediaPlayers.glyphCaret
                size: 12
                color: dropDown.opened ? Theme.accT : (caretMouse.containsMouse ? Theme.fg : Theme.mutedT)
            }

            MouseArea {
                id: caretMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onContainsMouseChanged: root._hover(caretCell, containsMouse)
                onClicked: dropDown.toggle()
            }
        }
    }
}
