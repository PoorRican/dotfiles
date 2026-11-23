pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Mpris
import qs
import qs.deco

// The media drop-down's content: what plays, how far it is, the transport
// buttons, and, when there is more than one player, the list to choose the one
// the bar follows from. It draws no frame of its own: the drop-down's sheet is
// behind it, and it pads itself (26 px at the sides, 18 at the top, 22 at the
// bottom).
//
//   title, artist, album     of the followed player (MediaPlayers.active)
//   position line            only when the player reports position and length;
//                            a click seeks (if the player can)
//   prev, play/pause, next   disabled when the player cannot
//   players                  only with two or more; a click follows that one,
//                            `auto` goes back to following what plays
//
// Keys: Space or Enter play/pause, Left/Right (h/l) previous/next track,
// Shift+Left/Right seek 5 s, Up/Down (k/j) follow the previous/next player,
// `a` follows what plays. Esc is handled by the drop-down.
//
// Album art is decoded at twice its size and loads in the background, and only
// while the drop-down is open.
FocusScope {
    id: root

    // The drop-down is open.
    property bool opened: false

    readonly property MprisPlayer player: MediaPlayers.active
    readonly property var players: MediaPlayers.players
    readonly property bool several: players.length > 1

    readonly property string title: player !== null ? player.trackTitle : ""
    readonly property string artist: player !== null ? player.trackArtist : ""
    readonly property string album: player !== null ? player.trackAlbum : ""
    readonly property real length: player !== null && player.lengthSupported ? player.length : 0
    // Only an http(s) or file URL is fetched.
    readonly property string artUrl: player !== null && /^(file|https?):\/\//.test(player.trackArtUrl) ? player.trackArtUrl : ""

    // The position line is shown: the player reports both numbers.
    readonly property bool timed: player !== null && player.positionSupported && player.lengthSupported && length > 0

    readonly property bool playing: player !== null && player.playbackState === MprisPlaybackState.Playing

    // Quickshell works `position` out from the last Position it fetched and the
    // clock, so reading it costs no D-Bus call (Quickshell itself re-fetches
    // Position after every playback-state or track change, whoever listens). A
    // binding only hears of the clock moving through positionChanged(), which
    // tick() emits once a second while the drop-down is open and the track plays.
    readonly property real position: player !== null && player.positionSupported ? player.position : 0

    readonly property int artSize: 72
    readonly property int step: 5

    readonly property int padX: 26
    readonly property int padTop: 18
    readonly property int padBottom: 22

    implicitWidth: 440
    implicitHeight: padTop + content.implicitHeight + padBottom

    // Nothing is on screen while the drop-down is closed, so nothing is refreshed.
    function tick(): void {
        const current = player;
        if (opened && current !== null)
            current.positionChanged();
    }

    onOpenedChanged: {
        if (opened)
            tick();
    }

    Connections {
        target: root.player

        function onTrackChanged(): void {
            root.tick();
        }

        function onPlaybackStateChanged(): void {
            root.tick();
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.opened && root.timed && root.player.playbackState === MprisPlaybackState.Playing
        onTriggered: root.tick()
    }

    Keys.onPressed: event => {
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        event.accepted = true;
        switch (event.key) {
        case Qt.Key_Space:
        case Qt.Key_Return:
        case Qt.Key_Enter:
            MediaPlayers.toggle();
            break;
        case Qt.Key_Left:
        case Qt.Key_H:
            if (shift)
                MediaPlayers.seekBy(-step);
            else
                MediaPlayers.previous();
            break;
        case Qt.Key_Right:
        case Qt.Key_L:
            if (shift)
                MediaPlayers.seekBy(step);
            else
                MediaPlayers.next();
            break;
        case Qt.Key_Up:
        case Qt.Key_K:
            MediaPlayers.followRelative(-1);
            break;
        case Qt.Key_Down:
        case Qt.Key_J:
            MediaPlayers.followRelative(1);
            break;
        case Qt.Key_A:
            MediaPlayers.auto();
            break;
        default:
            event.accepted = false;
        }
    }

    // The width of a time as long as the track needs, so the line does not move.
    RoleText {
        id: timeProbe

        visible: false
        role: "note"
        text: root.length >= 3600 ? "0:00:00" : "0:00"
    }

    Column {
        id: content

        x: root.padX
        y: root.padTop
        width: parent.width - 2 * root.padX
        spacing: 0

        // ---- nothing plays ---------------------------------------------------------
        Row {
            visible: root.player === null
            anchors.horizontalCenter: parent.horizontalCenter
            height: 64
            spacing: 14

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                glyph: "\uf001"
                color: Theme.mutedT
            }

            RoleText {
                anchors.verticalCenter: parent.verticalCenter
                role: "value"
                font.italic: true
                text: "Nothing playing"
                color: Theme.fg2
            }
        }

        // ---- what plays ------------------------------------------------------------
        Item {
            id: head

            visible: root.player !== null
            width: content.width
            height: Math.max(root.artUrl !== "" ? root.artSize : 0, info.implicitHeight)

            Item {
                id: artBox

                visible: root.artUrl !== ""
                width: root.artSize
                height: root.artSize

                // The plate, and its line over the picture's edge.
                CutShape {
                    anchors.fill: parent
                    cut: 0
                    fillColor: Theme.ink
                }

                Icon {
                    anchors.centerIn: parent
                    visible: art.status !== Image.Ready
                    size: 24
                    glyph: "\uf001"
                    color: Theme.mutedT
                }

                Image {
                    id: art

                    anchors.fill: parent
                    visible: status === Image.Ready
                    asynchronous: true
                    smooth: true
                    mipmap: false
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 2 * root.artSize
                    sourceSize.height: 2 * root.artSize
                }

                CutShape {
                    anchors.fill: parent
                    cut: 0
                    frame: "secondary"
                }

                // Follows the track while the drop-down is open, and keeps the
                // last image while it ghosts out.
                Binding {
                    target: art
                    property: "source"
                    value: root.artUrl
                    when: root.opened
                    restoreMode: Binding.RestoreNone
                }
            }

            Column {
                id: info

                x: artBox.visible ? artBox.width + 20 : 0
                width: head.width - x
                spacing: 4

                RoleText {
                    width: info.width
                    elide: Text.ElideRight
                    role: "caption"
                    text: root.player !== null ? root.player.identity + " \u00b7 " + MediaPlayers.stateOf(root.player) : ""
                    color: root.playing ? Theme.accT : Theme.mutedT
                }

                RoleText {
                    width: info.width
                    elide: Text.ElideRight
                    role: "subtitle"
                    font.italic: root.title === ""
                    text: root.title !== "" ? root.title : "(no title)"
                    color: root.title !== "" ? Theme.fg : Theme.mutedT
                }

                RoleText {
                    visible: root.artist !== ""
                    width: info.width
                    elide: Text.ElideRight
                    role: "value"
                    text: root.artist
                    color: Theme.fg2
                }

                RoleText {
                    visible: root.album !== ""
                    width: info.width
                    elide: Text.ElideRight
                    role: "note"
                    text: root.album
                    color: Theme.mutedT
                }
            }
        }

        Item {
            visible: root.player !== null
            width: 1
            height: 20
        }

        // ---- position --------------------------------------------------------------
        Item {
            visible: root.timed
            width: content.width
            height: 20

            RoleText {
                id: elapsed

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: timeProbe.implicitWidth
                horizontalAlignment: Text.AlignRight
                role: "note"
                text: MediaPlayers.clock(root.position)
                color: Theme.mutedT
            }

            MediaProgress {
                anchors.left: elapsed.right
                anchors.right: total.left
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                value: root.length > 0 ? root.position / root.length : 0
                seekable: root.player !== null && root.player.canSeek
                onSeekRequested: fraction => {
                    MediaPlayers.seekTo(fraction);
                    root.tick();
                }
            }

            RoleText {
                id: total

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: timeProbe.implicitWidth
                role: "note"
                text: MediaPlayers.clock(root.length)
                color: Theme.mutedT
            }
        }

        Item {
            visible: root.timed
            width: 1
            height: 14
        }

        // ---- transport -------------------------------------------------------------
        Item {
            visible: root.player !== null
            width: content.width
            height: previous.height

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 14

                Button {
                    id: previous

                    width: 64
                    size: "regular"
                    role: "icon"
                    label: MediaPlayers.glyphPrevious
                    enabled: root.player !== null && root.player.canGoPrevious
                    onClicked: MediaPlayers.previous()
                }

                Button {
                    width: 64
                    size: "regular"
                    role: "icon"
                    label: root.playing ? MediaPlayers.glyphPause : MediaPlayers.glyphPlay
                    toggled: root.playing
                    enabled: root.player !== null && root.player.canTogglePlaying
                    onClicked: MediaPlayers.toggle()
                }

                Button {
                    width: 64
                    size: "regular"
                    role: "icon"
                    label: MediaPlayers.glyphNext
                    enabled: root.player !== null && root.player.canGoNext
                    onClicked: MediaPlayers.next()
                }
            }
        }

        // ---- players ---------------------------------------------------------------
        Item {
            visible: root.several
            width: 1
            height: 26
        }

        Item {
            visible: root.several
            width: content.width
            height: auto.height

            RoleText {
                id: playersCaption

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                role: "label"
                text: "players"
                color: Theme.fg2
            }

            Rectangle {
                anchors.left: playersCaption.right
                anchors.leftMargin: 14
                anchors.right: auto.left
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                height: 1
                color: Theme.edge
            }

            Button {
                id: auto

                anchors.right: parent.right
                label: "auto"
                toggled: !MediaPlayers.pinned
                onClicked: MediaPlayers.auto()
            }
        }

        Item {
            visible: root.several
            width: 1
            height: 8
        }

        Column {
            visible: root.several
            x: -12
            width: content.width + 24

            Repeater {
                model: root.players

                delegate: Item {
                    id: entry

                    required property MprisPlayer modelData

                    readonly property bool current: entry.modelData === root.player
                    readonly property bool marked: current || rowMouse.containsMouse
                    readonly property string playState: MediaPlayers.stateOf(entry.modelData)

                    width: parent.width
                    height: 54

                    // The row under the pointer, or the player being followed.
                    Item {
                        anchors.fill: parent
                        opacity: entry.marked ? 1 : 0
                        visible: opacity > 0

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Theme.durFast
                                easing.type: Theme.easeOut
                            }
                        }

                        CutShape {
                            anchors.fill: parent
                            stair: true
                            fillColor: Theme.acc16
                        }

                        Rectangle {
                            x: 0
                            y: 6
                            width: 2
                            height: parent.height - 12
                            color: Theme.accent
                        }
                    }

                    DiamondMark {
                        x: 20
                        anchors.verticalCenter: parent.verticalCenter
                        kind: entry.current ? "solid" : "hollow"
                        color: entry.current ? Theme.accent : Theme.mutedT
                        size: 10
                        lineWidth: 1.3
                    }

                    Column {
                        x: 46
                        width: parent.width - x - 20
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        RoleText {
                            width: parent.width
                            elide: Text.ElideRight
                            role: "value"
                            text: entry.modelData.identity
                            color: entry.marked ? Theme.fg : Theme.fg2
                        }

                        RoleText {
                            width: parent.width
                            elide: Text.ElideRight
                            role: "note"
                            text: entry.playState + (entry.modelData.trackTitle !== "" ? " \u00b7 " + entry.modelData.trackTitle : "")
                            color: Theme.mutedT
                        }
                    }

                    MouseArea {
                        id: rowMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MediaPlayers.follow(entry.modelData)
                    }
                }
            }
        }

        // ---- keys ------------------------------------------------------------------
        Item {
            visible: root.player !== null
            width: 1
            height: 22
        }

        RoleText {
            visible: root.player !== null
            width: content.width
            role: "caption"
            lineHeightMode: Text.ProportionalHeight
            lineHeight: 1.5
            text: "space play  \u2190/\u2192 track  shift+\u2190/\u2192 seek" + (root.several ? "\n\u2191/\u2193 player  a auto" : "")
            color: Theme.mutedT
        }
    }
}
