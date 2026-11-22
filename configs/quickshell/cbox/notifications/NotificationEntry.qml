import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "Markup.js" as Markup
import qs

// One notification as the shell keeps it: a copy of what the sender said (the
// server's Notification object lives only while the sender waits for an
// answer; this record outlives it) plus what the shell knows about it, such as
// unread, shown as a popup, or the sender still waiting.
//
// NotificationCenter makes these, keeps them in its history and decides when
// each one pops up. The views read the fields and call the center's functions;
// they never touch `source`.
QtObject {
    id: entry

    // The server's notification while the sender is waiting (null once it was
    // closed, by us or by the sender): actions only work while it is set.
    property QtObject source: null
    readonly property bool live: source !== null

    // Our own number, unique within a run (the D-Bus id is reused on replace).
    property int seq: 0

    // ---- what the sender said (sync() copies it) -------------------------------
    property string appName: "unknown"
    // Image sources; "" when there is none.
    property string appIcon: ""
    property string image: ""
    property string summary: ""
    // The body as StyledText (Markup.body), safe to show with textFormat: StyledText.
    property string body: ""
    property int urgency: NotificationUrgency.Normal
    // The sender's timeout in ms: -1 none given, 0 never expire.
    property real expireMs: -1
    // 0..100 from the `value` hint, -1 without one.
    property real progress: -1
    // [{ identifier, text }] without the "default" action, which is the click on the notification.
    property var actions: []
    property bool hasDefault: false

    // ---- what the shell knows -------------------------------------------------
    // When it arrived or was last updated, ms since the epoch.
    property real time: Date.now()
    property bool unread: true
    // Kept in the history. false for a transient notification, which only pops up.
    property bool recorded: true
    // It came from before a shell reload: recorded, but never pops up.
    property bool lastGen: false
    // The record was cleared; waits for its popup to finish fading before it is destroyed.
    property bool forgotten: false

    // "none" | "queued" (waits for a free slot) | "shown" (wanted on screen).
    property string popup: "none"
    // The pointer is on the popup: its timeout waits.
    property bool hovered: false
    // The popup view still draws it (shown, or fading out). Set by the view.
    property bool drawn: false

    // How long the popup stays, in ms; 0: until closed. The sender's wish first,
    // then the setting for its urgency; critical stays.
    readonly property int timeoutMs: {
        if (expireMs > 0)
            return Math.round(expireMs);
        if (expireMs === 0 || urgency === NotificationUrgency.Critical)
            return 0;
        return 1000 * (urgency === NotificationUrgency.Low ? Settings.notifyTimeoutLow : Settings.notifyTimeout);
    }

    // The content changed under the same id (the sender replaced the notification).
    signal updated
    // The sender or the shell closed the notification; `source` is null by now.
    signal sourceClosed

    function _icon(name: string): string {
        if (name === "")
            return "";
        if (name.startsWith("/"))
            return "file://" + name;
        if (/^[a-z]+:/.test(name))
            return name;
        return Quickshell.iconPath(name, true);
    }

    function _signature(): string {
        return JSON.stringify([appName, appIcon, image, summary, body, urgency, expireMs, progress, actions, hasDefault]);
    }

    // Copies the content from `source`; true when something visible changed.
    function sync(): bool {
        const n = source;
        if (n === null)
            return false;
        const before = _signature();
        appName = n.appName !== "" ? n.appName : "unknown";
        appIcon = _icon(n.appIcon);
        image = n.image;
        summary = n.summary;
        body = Markup.body(n.body);
        urgency = n.urgency;
        expireMs = n.expireTimeout;
        const value = n.hints.value;
        progress = typeof value === "number" ? Math.max(0, Math.min(100, value)) : -1;
        const list = [];
        let withDefault = false;
        for (let i = 0; i < n.actions.length; ++i) {
            const action = n.actions[i];
            if (action.identifier === "default")
                withDefault = true;
            else
                list.push({ identifier: action.identifier, text: action.text });
        }
        actions = list;
        hasDefault = withDefault;
        return _signature() !== before;
    }

    // Invokes the action; the server closes the notification unless it is resident.
    // False when the sender is no longer waiting or has no such action.
    function invoke(identifier: string): bool {
        const n = source;
        if (n === null)
            return false;
        for (let i = 0; i < n.actions.length; ++i) {
            if (n.actions[i].identifier === identifier) {
                n.actions[i].invoke();
                return true;
            }
        }
        return false;
    }

    // Tells the sender the user closed it / it timed out.
    function dismiss(): void {
        if (source !== null)
            source.dismiss();
    }

    function expire(): void {
        if (source !== null)
            source.expire();
    }

    // Restarts the popup's countdown.
    function rearm(): void {
        countdown.restart();
    }

    property Timer countdown: Timer {
        interval: Math.max(1, entry.timeoutMs)
        running: entry.popup === "shown" && entry.timeoutMs > 0 && !entry.hovered
        onTriggered: entry.timedOut()
    }

    // The popup's time is up.
    signal timedOut

    // The Notification object is destroyed once its handlers return; `source`
    // is cleared here, in the handler, so nothing reads it afterwards.
    property Connections watch: Connections {
        target: entry.source
        ignoreUnknownSignals: true

        function onSummaryChanged(): void {
            entry._changed();
        }

        function onBodyChanged(): void {
            entry._changed();
        }

        function onUrgencyChanged(): void {
            entry._changed();
        }

        function onActionsChanged(): void {
            entry._changed();
        }

        function onImageChanged(): void {
            entry._changed();
        }

        function onAppIconChanged(): void {
            entry._changed();
        }

        function onAppNameChanged(): void {
            entry._changed();
        }

        function onExpireTimeoutChanged(): void {
            entry._changed();
        }

        function onHintsChanged(): void {
            entry._changed();
        }

        function onClosed(reason): void {
            entry.source = null;
            entry.sourceClosed();
        }
    }

    // A replacement changes several properties one signal each, after all of
    // them are set; one `updated` for the lot.
    function _changed(): void {
        Qt.callLater(_flush);
    }

    function _flush(): void {
        if (source !== null && sync())
            updated();
    }
}
