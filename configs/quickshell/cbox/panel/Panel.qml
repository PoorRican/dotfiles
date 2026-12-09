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
// The panel is a free-floating glass sheet `margin` px from the screen's edges (the
// layer-shell window is larger by the room of the sheet's soft shadow and passes the
// pointer through outside the sheet: PanelContent has the drawing).
//
// Overlay mode (default): the sheet slides in over everything, over fullscreen
// windows too, and takes the keyboard when it opens; Esc or a click outside
// closes it (a HyprlandFocusGrab on the panel window reports the outside click).
// Pinned: the same sheet at the same margin, but the window reserves the margin and the
// sheet's width (exclusive zone), so tiled windows sit beside it with their usual gap;
// still above a fullscreen window, it takes keyboard focus on demand, and ignores Esc /
// outside clicks. Its primary line pair then shows only while it holds the keyboard.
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
    property bool outputAttached: false

    function attachOutput(): void {
        if (outputAttached || !panelScreen)
            return;
        panel.screen = panelScreen;
        outputAttached = true;
    }

    // Hyprland closes the native layer on unplug. Keep the panel and its tab
    // contents alive, but cycle visibility before mapping the replacement.
    onPanelScreenChanged: {
        if (outputAttached) {
            outputAttached = false;
            panel.screen = null;
        }
        Qt.callLater(attachOutput);
    }
    Component.onCompleted: attachOutput()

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
    // panel is mapped, hands it the keyboard, and `cleared` fires when anything
    // outside the panel and the bar is clicked or touched. The bar is in the grab
    // so that its items stay clickable: a click on one reaches it and a drop-down
    // it opens takes the grab over (see below). The click that closes the panel is
    // not delivered to the window under it (Hyprland gives a press to the grabbed
    // surface and then ends the grab). Hyprland has one grab at a time: when a
    // drop-down opens while the unpinned panel is open, the drop-down's grab ends
    // this one, which closes the panel; a pinned panel has no grab and stays.
    HyprlandFocusGrab {
        windows: BarState.window !== null ? [panel, BarState.window] : [panel]
        active: root.outputAttached && root.open && !root.pinned

        onCleared: {
            if (root.outputAttached && root.open && !root.pinned)
                root.hide();
        }
    }

    PanelWindow {
        id: panel

        // Keep the close animation mapped, but never on a detached output.
        visible: root.outputAttached && (root.open || crt.alive)
        anchors {
            top: true
            left: true
            bottom: true
        }
        // The margin, the sheet, and the room its shadow needs to the right.
        implicitWidth: content.margin + Theme.panelWidth + Math.ceil(content.shadowRight)
        // Setting an exclusive zone switches to ExclusionMode.Normal: the panel sits
        // below the bar's strip, and reserves its margin and width only while pinned.
        exclusiveZone: root.pinned ? content.margin + Theme.panelWidth : 0
        color: "transparent"
        // Only the sheet takes the pointer; the shadow around it is the windows' below.
        mask: Region {
            item: content.sheetItem
        }

        WlrLayershell.namespace: "cbox-panel"
        // Always Overlay, pinned or not. Hyprland draws no Top layer above a
        // fullscreen window, and keeps no pointer for it: a pinned panel on Top that
        // was open when a window went fullscreen stayed open but invisible, and
        // the next Super+A closed it. An Overlay layer is above fullscreen windows
        // whenever it was opened.
        WlrLayershell.layer: WlrLayer.Overlay
        // Not Exclusive: Hyprland sends all pointer input to a layer with exclusive
        // keyboard focus, wherever the pointer is, so a click outside never
        // reached anything and the grab above never ended. OnDemand takes the
        // keyboard when the panel opens, and the grab (unpinned) gives it too.
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        FocusScope {
            id: scope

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
                // Until the sheet has left: the CRT look hides the content at once, ours animates it away.
                shown: root.open || content.alive
                slide: true
                grid: true

                PanelContent {
                    id: content

                    anchors.fill: parent
                    current: root.tab
                    panelOpen: root.open
                    pinned: root.pinned
                    focused: scope.activeFocus
                    unseen: root.unseen

                    onSelectRequested: index => root.selectTab(index)
                    onPinToggled: root.pinned = !root.pinned
                    onCloseRequested: root.hide()
                }
            }
        }
    }
}
