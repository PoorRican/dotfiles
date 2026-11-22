pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs

// The desktop's notification daemon: the server for org.freedesktop.Notifications,
// the history of what it received, and the rules that decide what pops up.
//
//   popups        NotificationPopups.qml draws `slots`: at most `popupLimit` at
//                 once, the rest of `queue` waits for a free slot
//   history       the drawer (NotificationDrawer.qml) lists `groups`
//   settings      Settings.notifyDnd, notifyTimeout and notifyTimeoutLow; the
//                 lists notifyMuted (applications whose popups are dropped) and
//                 notifySeen (every application seen: what the settings offer to mute)
//
// What a notification does, in order:
//   1. it is recorded in the history (unless the sender marked it transient)
//   2. it pops up unless do-not-disturb is on (critical ones pop up anyway), its
//      application is muted, or it came from before a shell reload
//   3. its popup goes away on timeout, on a click or on the close button; the
//      record stays. The sender stays waiting (`persistence`), and its actions
//      keep working from the drawer, until the user acts on it or clears it, or
//      the sender closes it, or a timeout the sender itself asked for runs out
//      (then it is told the notification expired)
//
// Starting: this singleton is created by the first thing that reads it
// (NotificationPopups.qml, which shell.qml instantiates) and starts the server.
Singleton {
    id: root

    // ---- what the views read ---------------------------------------------------

    // At most this many popups are on screen; more wait in `queue`.
    readonly property int popupLimit: 5
    // The history keeps this many; the oldest go first.
    readonly property int historyLimit: 100

    // Recorded notifications, newest first (NotificationEntry objects).
    property var history: []
    // The history grouped by application, newest group first: [{ app, entries }].
    readonly property var groups: _group(history)
    // How many history entries are unread (not yet seen in the drawer or acted on).
    property int unread: 0

    // The popups on screen, oldest first: those shown and those still fading out.
    property var slots: []
    // The popups waiting for a slot, oldest first.
    property var queue: []

    // Do-not-disturb (Settings.notifyDnd).
    readonly property bool dnd: Settings.notifyDnd === true

    // Application names whose popups are dropped (the notifications are still
    // recorded), and every application name seen so far, oldest first. Both are
    // Settings lists (notifyMuted, notifySeen), so they are kept with the other settings.
    readonly property var muted: _names(Settings.notifyMuted)
    readonly property var seenApps: _names(Settings.notifySeen)

    // Who owns org.freedesktop.Notifications: "unknown" until the first check,
    // "ours", "other" (another daemon; `otherName` says which) or "free".
    property string owner: "unknown"
    property string otherName: ""
    property int otherPid: 0
    readonly property bool blocked: owner === "other"

    // ---- API -------------------------------------------------------------------

    function toggleDnd(): void {
        Settings.set("notifyDnd", !dnd);
    }

    function isMuted(app: string): bool {
        return muted.indexOf(app) >= 0;
    }

    function setMuted(app: string, on: bool): void {
        if (on === isMuted(app))
            return;
        _noteApp(app);
        Settings.set("notifyMuted", on ? muted.concat([app]) : muted.filter(name => name !== app));
        _prune();
    }

    // The user closed a popup, or the notification: the sender is told. The record stays.
    function dismissPopup(entry: var): void {
        entry.unread = false;
        entry.dismiss();
        _finishPopup(entry);
    }

    // A click on a popup: its default action if it has one (and the sender is
    // still waiting), then the popup goes.
    function activatePopup(entry: var): void {
        entry.unread = false;
        if (!(entry.hasDefault && entry.invoke("default")))
            entry.dismiss();
        _finishPopup(entry);
    }

    // An action button, on a popup or in the drawer.
    function invokeAction(entry: var, identifier: string): void {
        entry.unread = false;
        entry.invoke(identifier);
        _finishPopup(entry);
    }

    // Removes one record, and tells the sender if it is still waiting.
    function clearEntry(entry: var): void {
        _forget(entry, false);
    }

    function clearApp(app: string): void {
        history.filter(entry => entry.appName === app).forEach(entry => _forget(entry, false));
    }

    function clearAll(): void {
        history.slice().forEach(entry => _forget(entry, false));
    }

    function markAllRead(): void {
        history.forEach(entry => {
            entry.unread = false;
        });
    }

    // The popup view calls this when a popup has finished fading out; its slot frees.
    function releaseSlot(entry: var): void {
        if (slots.indexOf(entry) < 0)
            return;
        slots = slots.filter(other => other !== entry);
        _dispose(entry);
        _pump();
    }

    // ---- receiving ---------------------------------------------------------------

    // The server hands over a notification; it is dropped unless tracked.
    function ingest(n: var): void {
        n.tracked = true;
        const entry = factory.createObject(root, { source: n, seq: ++_seq, lastGen: n.lastGeneration });
        entry.sync();
        entry.recorded = !n.transient;
        entry.unread = entry.recorded && !n.lastGeneration;
        entry.updated.connect(() => root._updated(entry));
        entry.sourceClosed.connect(() => root._sourceClosed(entry));
        entry.timedOut.connect(() => root._timedOut(entry));
        entry.unreadChanged.connect(() => root._recount());
        _noteApp(entry.appName);
        if (entry.recorded) {
            history = [entry].concat(history);
            _recount();
            while (history.length > historyLimit)
                _forget(history[history.length - 1], true);
        }
        _offer(entry);
    }

    property int _seq: 0

    Component {
        id: factory

        NotificationEntry {}
    }

    NotificationServer {
        id: server

        // What this daemon really does: the body (with its markup and links), the
        // actions, a history that keeps notifications after their popup (and keeps
        // the sender waiting), and images. No inline reply, no action icons, no
        // images inside the body.
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        actionsSupported: true
        persistenceSupported: true
        imageSupported: true
        keepOnReload: true

        onNotification: n => root.ingest(n)
    }

    // ---- popups ----------------------------------------------------------------

    // May this notification pop up now?
    function _mayPop(entry: var): bool {
        if (entry.lastGen || isMuted(entry.appName))
            return false;
        return !dnd || entry.urgency === NotificationUrgency.Critical;
    }

    function _offer(entry: var): void {
        if (!_mayPop(entry)) {
            // A transient one has no record to keep, nothing shows it: it is done.
            if (!entry.recorded)
                _forget(entry, true);
            return;
        }
        if (slots.indexOf(entry) >= 0) {
            // Still fading out from its last popup: it takes the slot back.
            entry.popup = "shown";
            return;
        }
        entry.popup = "queued";
        queue = queue.concat([entry]);
        _pump();
    }

    // Moves waiting popups into free slots; a critical one goes first.
    function _pump(): void {
        while (slots.length < popupLimit && queue.length > 0) {
            let at = queue.findIndex(entry => entry.urgency === NotificationUrgency.Critical);
            if (at < 0)
                at = 0;
            const entry = queue[at];
            queue = queue.filter((_, index) => index !== at);
            entry.popup = "shown";
            slots = slots.concat([entry]);
        }
    }

    // Takes the popup off the screen (the view fades it out); the record stays.
    function _hide(entry: var): void {
        if (entry.popup === "none")
            return;
        if (entry.popup === "queued")
            queue = queue.filter(other => other !== entry);
        entry.popup = "none";
        entry.hovered = false;
        // Not drawn (yet): there is nothing to fade out, free the slot now.
        if (slots.indexOf(entry) >= 0 && !entry.drawn)
            releaseSlot(entry);
    }

    // What happens to a popup the user acted on: it goes; a transient one is done with.
    function _finishPopup(entry: var): void {
        if (entry.recorded)
            _hide(entry);
        else
            _forget(entry, false);
    }

    // The drop of popups that may no longer show (do-not-disturb or a mute came on).
    function _prune(): void {
        queue.filter(entry => !_mayPop(entry)).forEach(entry => {
            if (entry.recorded)
                _hide(entry);
            else
                _forget(entry, true);
        });
    }

    onDndChanged: _prune()

    // The popup's time ran out. A timeout the sender asked for is the notification's
    // lifetime: the sender is told it expired (and no longer waits); the record
    // stays. Otherwise only the popup goes (the timeout is this shell's own), the
    // record stays and so does the sender's wait, so its actions keep working
    // from the drawer.
    function _timedOut(entry: var): void {
        if (!entry.recorded)
            _forget(entry, true);
        else if (entry.expireMs > 0 && entry.live)
            entry.expire();
        else
            _hide(entry);
    }

    // ---- records -----------------------------------------------------------------

    // The sender replaced the notification (same id, other content): it counts as
    // new again and pops up again.
    function _updated(entry: var): void {
        entry.lastGen = false;
        entry.time = Date.now();
        if (entry.recorded) {
            history = [entry].concat(history.filter(other => other !== entry));
            entry.unread = true;
            _recount();
        }
        if (entry.popup === "shown")
            entry.rearm();
        else if (entry.popup === "none")
            _offer(entry);
    }

    // The sender withdrew the notification, or we closed it: no popup any more,
    // no actions; a record stays in the history.
    function _sourceClosed(entry: var): void {
        if (entry.recorded)
            _hide(entry);
        else
            _forget(entry, true);
    }

    // Removes the record and the popup; the sender is told if it still waits.
    function _forget(entry: var, expired: bool): void {
        if (entry.forgotten)
            return;
        entry.forgotten = true;
        history = history.filter(other => other !== entry);
        entry.unread = false;
        _hide(entry);
        if (expired)
            entry.expire();
        else
            entry.dismiss();
        _recount();
        _dispose(entry);
    }

    // Destroys a cleared record once no popup draws it.
    function _dispose(entry: var): void {
        if (entry.forgotten && slots.indexOf(entry) < 0)
            entry.destroy(200);
    }

    function _recount(): void {
        unread = history.filter(entry => entry.unread).length;
    }

    function _group(list: var): var {
        const byApp = new Map();
        for (const entry of list) {
            if (!byApp.has(entry.appName))
                byApp.set(entry.appName, { app: entry.appName, entries: [] });
            byApp.get(entry.appName).entries.push(entry);
        }
        return Array.from(byApp.values());
    }

    // ---- muted and seen applications ----------------------------------------------

    readonly property int _seenLimit: 200

    function _names(value: var): var {
        return Array.isArray(value) ? value.filter(name => typeof name === "string" && name !== "") : [];
    }

    function _noteApp(app: string): void {
        if (seenApps.indexOf(app) >= 0)
            return;
        let list = seenApps.concat([app]);
        // Forget the oldest ones that are not muted.
        while (list.length > _seenLimit) {
            const drop = list.findIndex(name => !isMuted(name));
            if (drop < 0)
                break;
            list = list.filter((_, index) => index !== drop);
        }
        Settings.set("notifySeen", list);
    }

    // ---- who owns the bus name -----------------------------------------------------

    // Quickshell registers org.freedesktop.Notifications itself and does not say
    // whether that worked. When another daemon holds the name (dunst, today) it
    // logs a warning and registers again by itself once that daemon exits; this
    // only finds out who holds the name, so the bar can say so. It never touches
    // the other daemon.
    readonly property string _busName: "org.freedesktop.Notifications"

    // A check that was asked and not yet answered, and how many in a row never were
    // (no gdbus to ask with): after two, the polling stops with one message.
    property bool _asked: false
    property int _unanswered: 0
    property bool _polling: true
    // Consecutive checks that found the name without an owner.
    property int _freeSeen: 0

    function _answered(): void {
        _asked = false;
        _unanswered = 0;
    }

    function _setOwner(state: string, name: string, pid: int): void {
        const was = owner;
        owner = state;
        otherName = name;
        otherPid = pid;
        _freeSeen = state === "free" ? _freeSeen + 1 : 0;
        if (state === "free" && _freeSeen === 2)
            console.warn("cbox notifications: " + _busName + " has no owner and this shell does not hold it either (is the session bus reachable?)");
        if (state === was)
            return;
        if (state === "other")
            console.warn("cbox notifications: " + _busName + " is owned by " + name + " (pid " + pid + "), so this shell shows no notifications; it takes the name over when that daemon exits");
        else if (state === "ours")
            console.info("cbox notifications: this shell is the notification daemon" + (was === "other" ? " now (took over from the other daemon)" : ""));
    }

    function _checkOwner(): void {
        if (credentials.running || serverInfo.running)
            return;
        if (_asked && ++_unanswered >= 2) {
            _polling = false;
            console.error("cbox notifications: cannot run gdbus to find out who owns " + _busName + "; the bar will not show whether another daemon holds it");
            return;
        }
        _asked = true;
        credentials.running = true;
    }

    Timer {
        // Stops when this shell holds the name: nothing can take it from us.
        interval: 3000
        repeat: true
        running: root.owner !== "ours" && root._polling
        triggeredOnStart: true
        onTriggered: root._checkOwner()
    }

    Process {
        id: credentials

        command: ["gdbus", "call", "--session", "--dest", "org.freedesktop.DBus", "--object-path", "/org/freedesktop/DBus", "--method", "org.freedesktop.DBus.GetConnectionCredentials", root._busName]
        stdout: StdioCollector {
            // Empty when the name has no owner (gdbus fails and prints on stderr).
            onStreamFinished: {
                root._answered();
                const match = /'ProcessID': <uint32 (\d+)>/.exec(text);
                if (match === null)
                    root._setOwner("free", "", 0);
                else if (parseInt(match[1], 10) === Number(Quickshell.processId))
                    root._setOwner("ours", "", 0);
                else {
                    root._pendingPid = parseInt(match[1], 10);
                    serverInfo.running = true;
                }
            }
        }
    }

    property int _pendingPid: 0

    // The other daemon's name, from its own GetServerInformation.
    Process {
        id: serverInfo

        command: ["gdbus", "call", "--session", "--dest", root._busName, "--object-path", "/org/freedesktop/Notifications", "--method", "org.freedesktop.Notifications.GetServerInformation"]
        stdout: StdioCollector {
            onStreamFinished: {
                const match = /^\('([^']*)'/.exec(text.trim());
                root._setOwner("other", match !== null && match[1] !== "" ? match[1] : "another daemon", root._pendingPid);
            }
        }
    }
}
