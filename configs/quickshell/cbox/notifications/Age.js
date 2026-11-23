.pragma library

// How long ago a notification arrived, as the popups and the drawer print it:
// "now", "5m", "2h", "3d". `now` and `time` are ms since the epoch.
function ago(now, time) {
    var seconds = Math.max(0, Math.round((now - time) / 1000));
    if (seconds < 60)
        return "now";
    if (seconds < 3600)
        return Math.floor(seconds / 60) + "m";
    if (seconds < 86400)
        return Math.floor(seconds / 3600) + "h";
    return Math.floor(seconds / 86400) + "d";
}
