pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.agent
import qs.deco
import qs.settings

// Which agent profiles have a tab in the side panel, and for each its label,
// working directory and approval policy.
//
// The profiles offered are the ones on this machine (Agents.available); the
// ones with a tab are Config.profiles. A change is written to
// Settings.agentProfiles as the whole new list, Config.profiles follows it and
// agent/Agents.qml brings the running sessions in line: a profile that is added
// starts, one that is removed stops, a changed directory restarts that one
// session, a changed label or policy needs no restart. config.json stays the
// default until the list is changed here; "package default" goes back to it.
//
// Per profile, four rows: the switch (Enter or Space) with the state of its
// agent, then label, directory (Enter or Space edits: Enter keeps the text, Esc
// drops it) and policy (Left/Right or Enter flips auto/ask).
SettingsSection {
    id: root

    title: "agents"

    // The page is 527 px wide whatever it holds; see LookSection.
    implicitWidth: 527

    // What the last edit was refused for, "" when it was taken; and which row
    // (profile id and kind) it was refused in, where the note is shown.
    property string problem: ""
    property string problemId: ""
    property string problemKind: ""

    readonly property string home: Quickshell.env("HOME") || "/"

    readonly property var approvalOptions: [
        { value: "auto", label: "auto" },
        { value: "ask", label: "ask" }
    ]

    onActiveChanged: {
        if (active)
            Agents.refreshAvailable();
    }

    // One entry per row below: the switch of every profile (configured ones
    // first, in the order of the panel tabs, then the others found on this
    // machine) and, for a configured profile, its three settings.
    readonly property var lines: {
        const out = [];
        const taken = {};
        for (const profile of Config.profiles) {
            taken[profile.id] = true;
            const found = Agents.available.some(a => a.id === profile.id && a.adapter === profile.adapter);
            out.push({ kind: "enable", id: profile.id, adapter: profile.adapter, on: true, found: found });
            out.push({ kind: "label", id: profile.id, profile: profile });
            out.push({ kind: "cwd", id: profile.id, profile: profile });
            out.push({ kind: "approvals", id: profile.id, profile: profile });
        }
        for (const offered of Agents.available) {
            if (taken[offered.id] !== true)
                out.push({ kind: "enable", id: offered.id, adapter: offered.adapter, on: false, found: true });
        }
        return out;
    }

    // State of the session of profile `id`, "" when it has none.
    function stateOf(id: string): string {
        const session = Agents.sessions.find(s => s.agentId === id);
        return session !== undefined ? session.state : "";
    }

    // Writes `profiles` as the list of agent tabs. Config.profiles and the
    // sessions follow at once.
    function store(profiles: var): void {
        problem = "";
        Settings.set("agentProfiles", profiles);
    }

    // Refuses an edit of `kind` of profile `id`: the row says why.
    function refuse(id: string, kind: string, why: string): void {
        problemId = id;
        problemKind = kind;
        problem = why;
    }

    function copyOfProfiles(): var {
        return Config.profiles.map(p => ({ id: p.id, label: p.label, cwd: p.cwd, approvals: p.approvals, adapter: p.adapter }));
    }

    // Gives profile `id` a tab, or takes it away.
    function toggle(id: string, adapter: string, on: bool): void {
        const list = copyOfProfiles().filter(p => p.id !== id);
        if (on)
            list.push({ id: id, label: id, cwd: home, approvals: "ask", adapter: adapter });
        store(list);
    }

    // Changes fields of a profile; `patch` is { label } and so on.
    function edit(id: string, patch: var): void {
        store(copyOfProfiles().map(p => p.id === id ? Object.assign(p, patch) : p));
    }

    SettingNote {
        text: "Profiles with a tab in the side panel. Switching one on starts its agent, off stops it; a new directory restarts that agent only. Changes apply at once."
    }

    Repeater {
        model: root.lines

        delegate: SettingRow {
            id: row

            required property var modelData

            readonly property string kind: modelData.kind
            readonly property bool isEnable: kind === "enable"
            readonly property bool isText: kind === "label" || kind === "cwd"
            readonly property string current: kind === "label" ? modelData.profile.label : (kind === "cwd" ? modelData.profile.cwd : "")
            // The switch rows only: the profile has a tab, and exists on this machine.
            readonly property bool on: modelData.on === true
            readonly property bool found: modelData.found !== false
            // What the agent is doing: stopped | connecting | ready | working | error, "" for none.
            readonly property string agentState: isEnable && on && found ? root.stateOf(modelData.id) : ""

            // The state as the look's mark: a hollow diamond when idle, rising
            // diamonds while working, a solid urgent one on error.
            readonly property string markKind: agentState === "working" ? "rising" : (agentState === "error" ? "solid" : "hollow")
            readonly property color markColor: agentState === "working" ? Theme.accent
                : agentState === "error" ? Theme.urgent
                : agentState === "ready" ? Theme.accentDim
                : agentState === "connecting" ? Theme.accT : Theme.mutedT
            readonly property color stateColor: agentState === "error" ? Theme.urgT : (agentState === "working" ? Theme.accT : Theme.mutedT)

            // The name is drawn here, not by SettingRow, so that a long one is cut
            // short instead of running under the controls, and the settings of a
            // profile sit indented under it.
            readonly property real nameX: isEnable ? 16 : 34
            readonly property real nameRight: isEnable ? row.width - 12 - state_.width - 14 : 158 - 8

            // This row's edit was refused: the field says so in the urgent colour
            // and the reason is written under it.
            readonly property bool refused: isText && root.problem !== "" && root.problemId === modelData.id && root.problemKind === kind

            // A profile's own row stands a little apart from the settings of the one above.
            implicitHeight: isEnable ? 48 : (refused ? 42 + why.implicitHeight + 4 : 40)

            function commit(): void {
                const text = field.text.trim();
                if (text === row.current)
                    return;
                if (row.kind === "label" && text === "") {
                    root.refuse(modelData.id, row.kind, "the label of " + modelData.id + " cannot be empty");
                    field.text = row.current;
                } else if (row.kind === "cwd" && !text.startsWith("/")) {
                    root.refuse(modelData.id, row.kind, "the directory of " + modelData.id + " must be an absolute path (got '" + text + "')");
                    field.text = row.current;
                } else {
                    root.edit(modelData.id, row.kind === "label" ? { label: text } : { cwd: text });
                }
            }

            function flip(): void {
                root.edit(modelData.id, { approvals: modelData.profile.approvals === "auto" ? "ask" : "auto" });
            }

            onActivated: {
                if (kind === "enable") {
                    root.toggle(modelData.id, modelData.adapter, !modelData.on);
                } else if (isText) {
                    field.forceActiveFocus();
                    field.selectAll();
                } else {
                    flip();
                }
            }
            onClicked: {
                if (kind === "enable")
                    root.toggle(modelData.id, modelData.adapter, !modelData.on);
            }
            onAdjusted: direction => {
                if (kind === "enable")
                    root.toggle(modelData.id, modelData.adapter, direction > 0);
                else if (kind === "approvals")
                    flip();
            }

            RoleText {
                parent: row
                x: row.nameX
                width: Math.max(0, row.nameRight - x)
                y: row.isText ? 20 - height / 2 : (row.height - height) / 2
                role: "value"
                elide: Text.ElideRight
                text: row.isEnable ? row.modelData.id : (row.kind === "label" ? "label" : (row.kind === "cwd" ? "directory" : "approvals"))
                color: row.marked || (row.isEnable && row.on) ? Theme.fg : Theme.fg2
            }

            // enable: the state of the agent, then the switch.
            Row {
                id: state_

                visible: row.isEnable
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14

                Row {
                    visible: row.agentState !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    DiamondMark {
                        anchors.verticalCenter: parent.verticalCenter
                        kind: row.markKind
                        color: row.markColor
                    }

                    RoleText {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "caption"
                        text: row.agentState
                        color: row.stateColor
                    }
                }

                RoleText {
                    visible: row.isEnable && row.on && !row.found
                    anchors.verticalCenter: parent.verticalCenter
                    role: "note"
                    text: "not found on this machine"
                    color: Theme.urgT
                }

                Toggle {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: row.on
                    onToggled: value => root.toggle(row.modelData.id, row.modelData.adapter, value)
                }
            }

            // label and directory: a recessed text field.
            Item {
                visible: row.isText
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 3
                height: 34

                CutShape {
                    anchors.fill: parent
                    cut: Theme.cutSmall
                    fillColor: Theme.ink
                    frame: "secondary"
                    lineColor: field.activeFocus ? Theme.accent : (row.refused ? Theme.urgent : (fieldHover.hovered ? Theme.muted : Theme.edge))
                }

                HoverHandler {
                    id: fieldHover
                }

                // Carries the role's font to the field.
                RoleText {
                    id: fieldFont

                    visible: false
                    role: row.kind === "cwd" ? "code" : "value"
                }

                TextInput {
                    id: field

                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    text: row.current
                    color: Theme.fg
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.bg
                    font: fieldFont.font
                    selectByMouse: true

                    // Losing the focus keeps the text (onActiveFocusChanged).
                    onAccepted: field.focus = false
                    onActiveFocusChanged: {
                        if (!activeFocus)
                            row.commit();
                    }
                    Keys.onEscapePressed: event => {
                        field.text = row.current;
                        field.focus = false;
                        event.accepted = true;
                    }
                    Keys.onTabPressed: event => {
                        field.focus = false;
                        event.accepted = true;
                    }
                    Keys.onBacktabPressed: event => {
                        field.focus = false;
                        event.accepted = true;
                    }
                    Keys.onUpPressed: event => {
                        field.focus = false;
                        event.accepted = false;
                    }
                    Keys.onDownPressed: event => {
                        field.focus = false;
                        event.accepted = false;
                    }
                }
            }

            // Why the edit of this row was refused.
            RoleText {
                id: why

                parent: row
                visible: row.refused
                x: 34
                y: 42
                width: row.width - x - 12
                role: "note"
                wrapMode: Text.WordWrap
                text: root.problem
                color: Theme.urgT
            }

            // approvals: the two policies side by side, the chosen one solid.
            Choice {
                visible: row.kind === "approvals"
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 34
                cellWidth: 72
                value: row.modelData.profile !== undefined ? row.modelData.profile.approvals : ""
                options: root.approvalOptions
                onPicked: value => root.edit(row.modelData.id, { approvals: value })
            }
        }
    }

    EmptyLine {
        visible: root.lines.length === 0
        text: "No agent profile on this machine"
    }

    GroupHeading {
        text: "profiles"
    }

    SettingRow {
        label: "profiles on this machine"
        onActivated: Agents.refreshAvailable()
        onClicked: Agents.refreshAvailable()

        Button {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            label: "rescan"
            onClicked: Agents.refreshAvailable()
        }
    }

    SettingRow {
        label: "package default"
        onActivated: root.useDefault()
        onClicked: root.useDefault()

        Button {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            label: "restore"
            enabled: Config.profilesOverridden
            onClicked: root.useDefault()
        }
    }

    function useDefault(): void {
        if (!Config.profilesOverridden)
            return;
        problem = "";
        Settings.reset("agentProfiles");
    }

    SettingNote {
        text: Config.profilesOverridden
            ? "The list above replaces the one in config.json."
            : "The list above is the one in config.json."
    }
}
