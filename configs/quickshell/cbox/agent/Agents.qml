pragma Singleton

import QtQuick
import Quickshell
import qs
import qs.hermes

// The agents of the shell: one AgentSession per entry of Config.profiles, in
// that order. They live here, not in the panel, so they keep running while the
// panel is hidden. The first reference to `Agents` creates and starts them.
//
// The list follows Config.profiles while the shell runs (the settings change it):
//   - a profile that appears gets a session, created and started;
//   - one that disappears has its session stopped, then deleted;
//   - a changed label or approvals policy is written to the live session; the
//     policy is read at each request, so it applies from the next one on;
//   - a changed working directory restarts that one session (stop, wait until
//     it has stopped, set `cwd`, start); no other session is touched.
// `sessions` is reassigned only when its members or their order change, not for
// those in-place edits.
//
// The only place that knows which adapter type an adapter name from the config
// stands for, and which adapters exist.
Singleton {
    id: root

    // The AgentSessions of Config.profiles, in order.
    property var sessions: []

    // The profiles that exist on this machine, whether configured or not:
    // [{ id, label, adapter }]. Filled by the adapters' own discovery, empty
    // until the first scan has finished; refreshAvailable() looks again.
    readonly property var available: hermesProfiles.profiles

    function refreshAvailable(): void {
        hermesProfiles.refresh();
    }

    // id -> { profile, session, managed, target, restarting, retired } for the
    // sessions in `sessions`. `profile` is the Config entry the session follows.
    // `managed` is false for a session no adapter serves (it has nothing to stop
    // or start). `target` is the working directory the session has, or a restart
    // is heading for; `restarting` says one is under way; `retired` says the
    // entry has left the list.
    property var entries: ({})

    // Sessions on their way out and restarts waiting for a session to stop:
    // [{ session, since, finish }].
    property var waiting: []

    HermesProfiles {
        id: hermesProfiles
    }

    Component {
        id: hermes
        HermesSession {}
    }

    // A profile whose adapter is unknown still gets a session, in its place in
    // the order, so the panel shows why it does not work.
    Component {
        id: unavailable
        AgentSession {}
    }

    Connections {
        target: Config

        function onProfilesChanged(): void {
            root.reconcile();
        }
    }

    // A session with nothing left to do runs here until it has stopped, and for
    // at most as long as a gateway needs to be killed.
    Timer {
        id: watch
        interval: 100
        repeat: true
        running: root.waiting.length > 0
        onTriggered: root.poll()
    }

    function create(profile: var): var {
        const initial = {
            agentId: profile.id,
            label: profile.label,
            cwd: profile.cwd,
            approvals: profile.approvals
        };
        if (profile.adapter === "hermes")
            return { profile: profile, session: hermes.createObject(root, initial), managed: true, target: profile.cwd, restarting: false, retired: false };
        const session = unavailable.createObject(root, initial);
        session.errorText = "unknown adapter '" + profile.adapter + "' for agent " + profile.id;
        session.state = "error";
        console.error("cbox Agents: " + session.errorText);
        return { profile: profile, session: session, managed: false, target: profile.cwd, restarting: false, retired: false };
    }

    // Brings the sessions in line with Config.profiles.
    function reconcile(): void {
        const wanted = Config.profiles;
        const before = entries;
        const after = {};
        const order = [];
        const leaving = [];
        for (const profile of wanted) {
            let entry = before[profile.id];
            if (entry !== undefined && entry.profile.adapter !== profile.adapter) {
                leaving.push(entry);
                entry = undefined;
            }
            if (entry === undefined) {
                entry = create(profile);
                if (entry.managed)
                    entry.session.start();
            } else {
                update(entry, profile);
            }
            after[profile.id] = entry;
            order.push(entry.session);
        }
        entries = after;
        if (order.length !== sessions.length || order.some((session, i) => session !== sessions[i]))
            sessions = order;
        // After `sessions` moved on, so that no panel tab still shows what goes.
        for (const id of Object.keys(before)) {
            if (after[id] === undefined)
                leaving.push(before[id]);
        }
        for (const entry of leaving)
            retire(entry);
    }

    // A profile that stays: label and policy in place, directory by restart.
    function update(entry: var, profile: var): void {
        const session = entry.session;
        if (entry.profile.label !== profile.label)
            session.label = profile.label;
        if (entry.profile.approvals !== profile.approvals)
            session.approvals = profile.approvals;
        entry.profile = profile;
        if (profile.cwd !== entry.target)
            moveTo(entry, profile.cwd);
    }

    // Makes `cwd` the working directory of the session: a restart of that session
    // alone. A change that arrives while the session is still stopping only moves
    // the target the restart is heading for.
    function moveTo(entry: var, cwd: string): void {
        entry.target = cwd;
        if (!entry.managed) {
            entry.session.cwd = cwd;
            return;
        }
        if (entry.restarting)
            return;
        entry.restarting = true;
        entry.session.stop();
        whenStopped(entry.session, () => {
            entry.restarting = false;
            if (entry.retired)
                return;
            entry.session.cwd = entry.target;
            entry.session.start();
        });
    }

    // Stops the session of an entry that left the list, then deletes it.
    function retire(entry: var): void {
        entry.retired = true;
        if (!entry.managed) {
            entry.session.destroy();
            return;
        }
        entry.session.stop();
        whenStopped(entry.session, () => entry.session.destroy());
    }

    // Runs `then` once `session` has stopped, or after 8 s (the gateway is
    // killed after 5) when it has not.
    function whenStopped(session: var, then: var): void {
        waiting = waiting.concat([{ session: session, since: Date.now(), finish: then }]);
        poll();
    }

    function poll(): void {
        const keep = [];
        const done = [];
        for (const job of waiting) {
            const stopped = job.session.state === "stopped";
            const overdue = Date.now() - job.since > 8000;
            if (stopped || overdue) {
                if (!stopped)
                    console.warn("cbox Agents: " + job.session.agentId + " did not stop in time");
                done.push(job);
            } else {
                keep.push(job);
            }
        }
        waiting = keep;
        for (const job of done)
            job.finish();
    }

    Component.onCompleted: {
        reconcile();
        refreshAvailable();
    }
}
