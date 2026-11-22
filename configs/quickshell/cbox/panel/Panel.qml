pragma ComponentBehavior: Bound

import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.agent
import qs.crt

// The left side panel: agent tabs (one per Config.profiles entry) plus `today`.
//
// Overlay mode (default): a layer-shell window over everything, with
// exclusive keyboard focus; Esc or a click outside closes it (a
// HyprlandFocusGrab on the panel window reports the outside click).
// Pinned: the panel reserves its width (exclusive zone) so tiled windows sit
// beside it, takes keyboard focus on demand, and ignores Esc / outside clicks.
//
// The agents live in the Agents singleton, not in the tabs, so they keep
// running while the panel is hidden. While it is hidden a finished turn, an
// agent error, or an approval or question waiting for the user raises a
// desktop notification.
//
// IPC (`quickshell ipc -c cbox call panel <function>`): toggle, open, close,
// openTab <id|today|1-based index>, togglePin, status, crt <bool>. Not `show`: the CLI
// parses `ipc call panel show` as the `ipc show` subcommand.
Scope {
    id: root

    property bool open: false
    property bool pinned: false
    property int tab: 0

    // { tabIndex: true }: a turn finished or a request arrived there while nobody
    // was looking.
    property var unseen: ({})
    // { tabIndex: true }: an error notification was sent and the agent has not
    // been ready since, so a restart loop does not notify on every attempt.
    property var errorNotified: ({})

    readonly property int tabCount: Config.profiles.length + 1

    // The widest screen: the 3440x1440 monitor.
    function widestScreen() {
        const screens = Quickshell.screens;
        let best = null;
        for (let i = 0; i < screens.length; ++i) {
            if (best === null || screens[i].width > best.width)
                best = screens[i];
        }
        return best;
    }

    readonly property var panelScreen: widestScreen()

    // ---- visibility and tab selection --------------------------------------

    function markSeen(index: int): void {
        if (unseen[index] !== true)
            return;
        const next = Object.assign({}, unseen);
        delete next[index];
        unseen = next;
    }

    function focusCurrent(): void {
        if (open)
            content.focusCurrent();
    }

    function show(): void {
        open = true;
        markSeen(tab);
        Qt.callLater(focusCurrent);
    }

    function hide(): void {
        open = false;
    }

    function toggle(): void {
        if (open)
            hide();
        else
            show();
    }

    function selectTab(index: int): void {
        if (index < 0 || index >= tabCount)
            return;
        tab = index;
        markSeen(index);
        Qt.callLater(focusCurrent);
    }

    // Profile id, label, "today", or a 1-based index.
    function indexOfTab(name: string): int {
        const profiles = Config.profiles;
        for (let i = 0; i < profiles.length; ++i) {
            if (profiles[i].id === name || profiles[i].label === name)
                return i;
        }
        if (name === "today")
            return profiles.length;
        const n = parseInt(name, 10);
        return n >= 1 && n <= tabCount ? n - 1 : -1;
    }

    function showTab(name: string): void {
        const index = indexOfTab(name);
        if (index < 0) {
            console.warn("cbox panel: unknown tab '" + name + "'");
            return;
        }
        selectTab(index);
        show();
    }

    // ---- agents and notifications ------------------------------------------

    function notify(urgency: string, title: string, body: string): void {
        const escaped = body.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
        Quickshell.execDetached(["notify-send", "-a", "cbox-shell", "-u", urgency, title, escaped]);
    }

    function collapse(text: string): string {
        return text.replace(/\s+/g, " ").trim().substring(0, 240);
    }

    function lastAgentText(session): string {
        const rows = session.messages;
        for (let i = rows.count - 1; i >= 0; --i) {
            const row = rows.get(i);
            if (row.kind === "agent")
                return collapse(row.text);
        }
        return "";
    }

    // The newest approval's title, or the first line of the newest question.
    function requestText(session, reason: string): string {
        if (reason === "approval") {
            const list = session.approvalRequests;
            return list.length > 0 ? collapse(list[list.length - 1].title) : "";
        }
        const list = session.questions;
        const items = list.length > 0 ? list[list.length - 1].items : [];
        return items && items.length > 0 ? collapse(items[0].text) : "";
    }

    function flagUnseen(index: int): void {
        const next = Object.assign({}, unseen);
        next[index] = true;
        unseen = next;
    }

    function turnFinished(index: int, outcome: string): void {
        // The user cancelled it.
        if (outcome === "interrupted")
            return;
        if (open && tab === index)
            return;
        flagUnseen(index);
        if (open)
            return;
        const session = Agents.sessions[index];
        const label = Config.profiles[index].label;
        if (outcome === "error") {
            const detail = session.errorText !== "" ? session.errorText : lastAgentText(session);
            notify("critical", label + ": turn failed", detail !== "" ? detail : "the turn ended with an error");
            return;
        }
        const text = lastAgentText(session);
        notify("normal", label + ": turn finished", text !== "" ? text : outcome);
    }

    // The agent waits for an approval or an answer.
    function attentionNeeded(index: int, reason: string): void {
        if (open && tab === index)
            return;
        flagUnseen(index);
        if (open)
            return;
        const text = requestText(Agents.sessions[index], reason);
        notify("normal", Config.profiles[index].label + (reason === "approval" ? ": approval needed" : ": question for you"),
            text !== "" ? text : "waiting for you");
    }

    function agentStateChanged(index: int): void {
        const session = Agents.sessions[index];
        if (!session)
            return;
        if (session.state === "ready")
            errorNotified[index] = false;
        if (session.state === "error" && errorNotified[index] !== true && !open) {
            errorNotified[index] = true;
            notify("critical", Config.profiles[index].label + ": agent error", session.errorText);
        }
    }

    // Listens to each agent for the notifications above.
    Instantiator {
        model: Agents.sessions

        delegate: Connections {
            id: watch

            required property var modelData
            required property int index

            target: watch.modelData

            function onTurnFinished(outcome: string): void {
                root.turnFinished(watch.index, outcome);
            }

            function onStateChanged(): void {
                root.agentStateChanged(watch.index);
            }

            function onAttentionNeeded(reason: string): void {
                root.attentionNeeded(watch.index, reason);
            }
        }
    }

    IpcHandler {
        target: "panel"

        function toggle(): void {
            root.toggle();
        }

        function open(): void {
            root.show();
        }

        function close(): void {
            root.hide();
        }

        function openTab(tab: string): void {
            root.showTab(tab);
        }

        function togglePin(): void {
            root.pinned = !root.pinned;
        }

        // One line per call, for scripts and status indicators.
        function status(): string {
            const parts = [];
            for (let i = 0; i < Config.profiles.length; ++i) {
                const session = Agents.sessions[i];
                parts.push(Config.profiles[i].id + "=" + (session ? session.state : "absent"));
            }
            return parts.join(" ") + " open=" + root.open + " pinned=" + root.pinned;
        }

        function crt(on: bool): void {
            Settings.crt = on;
        }
    }

    // ---- windows -----------------------------------------------------------

    // Outside-click dismissal for overlay mode, through the hyprland_focus_grab_v1
    // Wayland protocol (no Hyprland IPC socket involved). It needs no extra
    // surface, so it also works over fullscreen windows. The grab starts once the
    // panel is mapped; `cleared` fires when anything outside the panel is clicked
    // or touched.
    HyprlandFocusGrab {
        windows: [panel]
        active: root.open && !root.pinned

        onCleared: {
            if (root.open && !root.pinned)
                root.hide();
        }
    }

    PanelWindow {
        id: panel

        screen: root.panelScreen
        // Stays mapped while the close ghost decays.
        visible: root.open || crt.alive
        anchors {
            top: true
            left: true
            bottom: true
        }
        implicitWidth: Theme.panelWidth
        // Setting an exclusive zone switches to ExclusionMode.Normal: the panel sits
        // below Waybar's strip, and reserves its width only while pinned.
        exclusiveZone: root.pinned ? Theme.panelWidth : 0
        color: "transparent"

        WlrLayershell.namespace: "cbox-panel"
        WlrLayershell.layer: root.pinned ? WlrLayer.Top : WlrLayer.Overlay
        WlrLayershell.keyboardFocus: !root.open ? WlrKeyboardFocus.None
            : root.pinned ? WlrKeyboardFocus.OnDemand
            : WlrKeyboardFocus.Exclusive

        FocusScope {
            anchors.fill: parent
            focus: true

            // Reached only for keys the focused tab did not accept.
            Keys.onEscapePressed: {
                if (!root.pinned)
                    root.hide();
            }

            CrtSurface {
                id: crt

                anchors.fill: parent
                shown: root.open
                slide: true
                grid: true

                PanelContent {
                    id: content

                    anchors.fill: parent
                    current: root.tab
                    panelOpen: root.open
                    pinned: root.pinned
                    unseen: root.unseen

                    onSelectRequested: index => root.selectTab(index)
                    onPinToggled: root.pinned = !root.pinned
                    onCloseRequested: root.hide()
                }
            }
        }
    }
}
