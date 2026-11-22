pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Which media player the shell follows, and the commands it gives it. The bar
// item (bar/items/NowPlayingItem.qml) and the drop-down (MediaView.qml) both
// read `active`; nothing else talks to MPRIS.
//
// A player can vanish at any moment (the app quits, the tab closes). Nothing in
// here keeps a reference to a player outside a binding that Quickshell's list
// re-runs when the list changes, and every command reads `active` fresh and
// checks it, so a vanished player costs a hidden item, never an error.
//
// `active`, the player followed, is the first that applies:
//   1. the one the user chose in the drop-down (`chosen`), while it exists
//   2. the one that started playing last, while it plays
//   3. any player that plays
//   4. the one that played last, while it exists (paused now)
//   5. any paused player, then any player at all
Singleton {
    id: root

    // Players whose name (the part of the bus name after org.mpris.MediaPlayer2.)
    // is listed here are left out entirely, as Waybar's `ignored-players` left
    // them out: every browser tab with a video is a player, and none of them
    // belongs on the bar. `playerctld` is not a player but a proxy that mirrors
    // whichever player was active last: listed, it would show every player twice
    // and bring the ignored ones back.
    readonly property var ignoredPlayers: ["firefox", "chromium", "brave", "vivaldi", "playerctld"]

    // The players that count, in Quickshell's order.
    readonly property var players: Mpris.players.values.filter(player => !isIgnored(player))

    // The player the bar follows; null when there is none.
    readonly property MprisPlayer active: pick()

    // D-Bus name of the player the user picked; "" follows what plays.
    property string chosen: ""

    // D-Bus name of the player that started playing last.
    property string lastPlaying: ""

    // The user's choice is in force (it names the player being followed).
    readonly property bool pinned: active !== null && chosen !== "" && active.dbusName === chosen

    // Glyphs (Nerd Font, Font Awesome block).
    readonly property string glyphPlay: "\uf04b"
    readonly property string glyphPause: "\uf04c"
    readonly property string glyphStop: "\uf04d"
    readonly property string glyphPrevious: "\uf048"
    readonly property string glyphNext: "\uf051"
    readonly property string glyphCaret: "\uf0d7"

    function isIgnored(player: MprisPlayer): bool {
        const name = player.dbusName.replace(/^org\.mpris\.MediaPlayer2\./, "").split(".")[0].toLowerCase();
        return ignoredPlayers.indexOf(name) >= 0;
    }

    function pick(): var {
        const list = players;
        if (list.length === 0)
            return null;
        const named = name => list.find(player => player.dbusName === name);
        const playing = list.filter(player => player.playbackState === MprisPlaybackState.Playing);

        const picked = named(chosen);
        if (picked !== undefined)
            return picked;
        const latest = named(lastPlaying);
        if (latest !== undefined && latest.playbackState === MprisPlaybackState.Playing)
            return latest;
        if (playing.length > 0)
            return playing[0];
        if (latest !== undefined)
            return latest;
        const paused = list.find(player => player.playbackState === MprisPlaybackState.Paused);
        return paused !== undefined ? paused : list[0];
    }

    // "playing", "paused" or "stopped" for the player; "" for none.
    function stateOf(player: MprisPlayer): string {
        if (player === null)
            return "";
        return player.playbackState === MprisPlaybackState.Playing ? "playing"
            : player.playbackState === MprisPlaybackState.Paused ? "paused" : "stopped";
    }

    // The glyph of the player's state: play, pause or stop.
    function glyphOf(player: MprisPlayer): string {
        const state = stateOf(player);
        return state === "playing" ? glyphPlay : state === "paused" ? glyphPause : glyphStop;
    }

    // "title · artist", just the title without an artist, the player's name
    // without a title.
    function summary(player: MprisPlayer): string {
        if (player === null)
            return "";
        if (player.trackTitle === "")
            return player.identity;
        return player.trackArtist === "" ? player.trackTitle : player.trackTitle + " · " + player.trackArtist;
    }

    // m:ss, or h:mm:ss from an hour on.
    function clock(seconds: real): string {
        const total = Math.max(0, Math.floor(isFinite(seconds) ? seconds : 0));
        const s = total % 60;
        const m = Math.floor(total / 60) % 60;
        const h = Math.floor(total / 3600);
        const two = n => (n < 10 ? "0" : "") + n;
        return h > 0 ? h + ":" + two(m) + ":" + two(s) : m + ":" + two(s);
    }

    // ---- commands: each acts on the player followed now, if it can ----------------

    function toggle(): void {
        const player = active;
        if (player !== null && player.canTogglePlaying)
            player.togglePlaying();
    }

    function previous(): void {
        const player = active;
        if (player !== null && player.canGoPrevious)
            player.previous();
    }

    function next(): void {
        const player = active;
        if (player !== null && player.canGoNext)
            player.next();
    }

    // Moves the position by `seconds` (negative: back).
    function seekBy(seconds: real): void {
        const player = active;
        if (player !== null && player.canSeek)
            player.seek(seconds);
    }

    // Jumps to `fraction` (0..1) of the track.
    function seekTo(fraction: real): void {
        const player = active;
        if (player !== null && player.canSeek && player.positionSupported && player.lengthSupported && player.length > 0)
            player.position = Math.max(0, Math.min(1, fraction)) * player.length;
    }

    // Follows `player` until it goes away or the user chooses `auto`.
    function follow(player: MprisPlayer): void {
        if (player !== null)
            chosen = player.dbusName;
    }

    // Follows the player at `offset` places from the followed one in the list.
    function followRelative(offset: int): void {
        const list = players;
        const at = list.findIndex(player => player === active);
        if (at < 0 || list.length < 2)
            return;
        follow(list[Math.max(0, Math.min(list.length - 1, at + offset))]);
    }

    // Back to following what plays.
    function auto(): void {
        chosen = "";
    }

    // A choice dies with its player: the same app starting again is a new player.
    onPlayersChanged: {
        if (chosen !== "" && !players.some(player => player.dbusName === chosen))
            chosen = "";
        if (lastPlaying !== "" && !players.some(player => player.dbusName === lastPlaying))
            lastPlaying = "";
    }

    // Notes which player started playing last.
    Instantiator {
        model: Mpris.players

        delegate: QtObject {
            id: watcher

            required property MprisPlayer modelData

            readonly property bool playing: modelData !== null && modelData.playbackState === MprisPlaybackState.Playing

            function note(): void {
                if (playing)
                    root.lastPlaying = modelData.dbusName;
            }

            onPlayingChanged: note()
            Component.onCompleted: note()
        }
    }
}
