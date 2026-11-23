pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.Mpris
import qs
import qs.deco

// The media drop-down's content: what plays, how far it is, the transport
// buttons, and, when there is more than one player, the list to choose the one
// the bar follows from.
//
//   title, artist, album     of the followed player (MediaPlayers.active)
//   position bar             only when the player reports position and length;
//                            a click seeks (if the player can)
//   prev, play/pause, next   disabled when the player cannot
//   players                  only with two or more; a click follows that one,
//                            `auto` goes back to following what plays
//
// Keys: Space or Enter play/pause, Left/Right (h/l) previous/next track,
// Shift+Left/Right seek 5 s, Up/Down (k/j) follow the previous/next player,
// `a` follows what plays. Esc is handled by the drop-down.
//
// Album art is small and unsmoothed (decoded to 32 px, shown at 64 px with
// hard pixels) and loads in the background, and only while the drop-down is
// open.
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

    // The position bar is shown: the player reports both numbers.
    readonly property bool timed: player !== null && player.positionSupported && player.lengthSupported && length > 0

    // Quickshell works `position` out from the last Position it fetched and the
    // clock, so reading it costs no D-Bus call (Quickshell itself re-fetches
    // Position after every playback-state or track change, whoever listens). A
    // binding only hears of the clock moving through positionChanged(), which
    // tick() emits once a second while the drop-down is open and the track plays.
    readonly property real position: player !== null && player.positionSupported ? player.position : 0

    readonly property int artSize: 64
    readonly property int step: 5

    implicitWidth: 400
    implicitHeight: content.implicitHeight + 2 * Theme.pad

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

    TextMetrics {
        id: timeMetrics

        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        text: root.length >= 3600 ? "0:00:00" : "0:00"
    }

    Column {
        id: content

        x: Theme.pad
        y: Theme.pad
        width: parent.width - 2 * Theme.pad
        spacing: Theme.pad

        RoleText {
            visible: root.player === null
            width: content.width
            horizontalAlignment: Text.AlignHCenter
            text: "nothing playing"
            color: Theme.muted
        }

        // ---- what plays ------------------------------------------------------------
        Item {
            id: head

            visible: root.player !== null
            width: content.width
            height: Math.max(root.artUrl !== "" ? root.artSize : 0, info.implicitHeight)

            Rectangle {
                id: artBox

                visible: root.artUrl !== ""
                width: root.artSize
                height: root.artSize
                color: Theme.bgAlt
                border.width: Theme.border
                border.color: Theme.edge

                RoleText {
                    anchors.centerIn: parent
                    visible: art.status !== Image.Ready
                    text: "\uf001"
                    color: Theme.muted
                }

                Image {
                    id: art

                    anchors.fill: parent
                    anchors.margins: Theme.border
                    visible: status === Image.Ready
                    asynchronous: true
                    smooth: false
                    mipmap: false
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 32
                    sourceSize.height: 32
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

                x: artBox.visible ? artBox.width + Theme.pad : 0
                width: head.width - x
                spacing: 2

                RoleText {
                    width: info.width
                    elide: Text.ElideRight
                    text: root.title !== "" ? root.title : "(no title)"
                    color: root.title !== "" ? Theme.accent : Theme.muted
                    font.bold: true
                }

                RoleText {
                    visible: root.artist !== ""
                    width: info.width
                    elide: Text.ElideRight
                    text: root.artist
                }

                RoleText {
                    visible: root.album !== ""
                    width: info.width
                    elide: Text.ElideRight
                    text: root.album
                    color: Theme.muted
                }

                RoleText {
                    width: info.width
                    elide: Text.ElideRight
                    text: root.player !== null ? root.player.identity + " · " + MediaPlayers.stateOf(root.player) : ""
                    color: Theme.muted
                }
            }
        }

        // ---- position --------------------------------------------------------------
        Item {
            visible: root.timed
            width: content.width
            height: Theme.fontSize + 4

            RoleText {
                id: elapsed

                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: timeMetrics.width
                horizontalAlignment: Text.AlignRight
                text: MediaPlayers.clock(root.position)
            }

            MediaProgress {
                anchors.left: elapsed.right
                anchors.right: total.left
                anchors.leftMargin: Theme.pad
                anchors.rightMargin: Theme.pad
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
                width: timeMetrics.width
                text: MediaPlayers.clock(root.length)
                color: Theme.muted
            }
        }

        // ---- transport -------------------------------------------------------------
        Item {
            visible: root.player !== null
            width: content.width
            height: previous.implicitHeight

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.pad

                Button {
                    id: previous

                    width: 56
                    role: "icon"
                    label: MediaPlayers.glyphPrevious
                    enabled: root.player !== null && root.player.canGoPrevious
                    onClicked: MediaPlayers.previous()
                }

                Button {
                    width: 56
                    role: "icon"
                    label: root.player !== null && root.player.playbackState === MprisPlaybackState.Playing ? MediaPlayers.glyphPause : MediaPlayers.glyphPlay
                    enabled: root.player !== null && root.player.canTogglePlaying
                    onClicked: MediaPlayers.toggle()
                }

                Button {
                    width: 56
                    role: "icon"
                    label: MediaPlayers.glyphNext
                    enabled: root.player !== null && root.player.canGoNext
                    onClicked: MediaPlayers.next()
                }
            }
        }

        // ---- players ---------------------------------------------------------------
        Rectangle {
            visible: root.several
            width: content.width
            height: Theme.border
            color: Theme.edge
        }

        Item {
            visible: root.several
            width: content.width
            height: auto.implicitHeight

            RoleText {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "players"
                color: Theme.muted
            }

            Button {
                id: auto

                anchors.right: parent.right
                label: "auto"
                toggled: !MediaPlayers.pinned
                onClicked: MediaPlayers.auto()
            }
        }

        Column {
            visible: root.several
            width: content.width

            Repeater {
                model: root.players

                delegate: Item {
                    id: entry

                    required property MprisPlayer modelData

                    readonly property bool current: entry.modelData === root.player
                    readonly property color tone: current ? Theme.bg : (rowMouse.containsMouse ? Theme.accent : Theme.fg)

                    width: content.width
                    height: Theme.fontSize + Theme.pad

                    Rectangle {
                        anchors.fill: parent
                        color: entry.current ? Theme.accent : (rowMouse.containsMouse ? Theme.bgAlt : "transparent")
                    }

                    RoleText {
                        id: mark

                        x: Theme.pad / 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.fontSize
                        text: MediaPlayers.glyphOf(entry.modelData)
                        color: entry.tone
                    }

                    RoleText {
                        id: name

                        anchors.left: mark.right
                        anchors.leftMargin: Theme.pad / 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: 112
                        elide: Text.ElideRight
                        text: entry.modelData.identity
                        color: entry.tone
                    }

                    RoleText {
                        anchors.left: name.right
                        anchors.leftMargin: Theme.pad
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.pad / 2
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: entry.modelData.trackTitle
                        color: entry.current ? Theme.bg : Theme.muted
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
        RoleText {
            visible: root.player !== null
            width: content.width
            text: "space play  ←/→ track  shift+←/→ seek" + (root.several ? "\n↑/↓ player  a auto" : "")
            color: Theme.muted
        }
    }
}
