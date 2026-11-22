pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.agent
import qs.panel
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
// Per profile, four rows: the switch (Enter or Space), then label, directory
// (Enter or Space edits: Enter keeps the text, Esc drops it) and policy
// (Left/Right or Enter flips auto/ask).
SettingsSection {
    id: root

    title: "agents"

    // What the last edit was refused for, "" when it was taken.
    property string problem: ""

    readonly property string home: Quickshell.env("HOME") || "/"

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
            readonly property bool isText: kind === "label" || kind === "cwd"
            readonly property string current: kind === "label" ? modelData.profile.label : (kind === "cwd" ? modelData.profile.cwd : "")
            // The switch rows only: the profile has a tab, and exists on this machine.
            readonly property bool on: modelData.on === true
            readonly property bool found: modelData.found !== false

            implicitWidth: 480
            label: kind === "enable" ? modelData.id : (kind === "label" ? "  label" : (kind === "cwd" ? "  directory" : "  approvals"))

            function commit(): void {
                const text = field.text.trim();
                if (text === row.current)
                    return;
                if (row.kind === "label" && text === "") {
                    root.problem = "the label of " + modelData.id + " cannot be empty";
                    field.text = row.current;
                } else if (row.kind === "cwd" && !text.startsWith("/")) {
                    root.problem = "the directory of " + modelData.id + " must be an absolute path (got '" + text + "')";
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

            // enable: the state of the agent, then "on" / "off" and the box.
            Row {
                visible: row.kind === "enable"
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.pad

                PixelText {
                    visible: row.on
                    text: row.found ? root.stateOf(row.modelData.id) : "not found on this machine"
                    color: !row.found || root.stateOf(row.modelData.id) === "error" ? Theme.urgent : Theme.muted
                }

                PixelText {
                    text: row.on ? "on" : "off"
                    color: row.on ? Theme.accent : Theme.muted
                }

                Rectangle {
                    width: Theme.fontSize + 2
                    height: Theme.fontSize + 2
                    color: row.on ? Theme.accent : "transparent"
                    border.width: Theme.border
                    border.color: row.on ? Theme.accent : Theme.edge

                    PixelText {
                        anchors.centerIn: parent
                        visible: row.on
                        text: "x"
                        color: Theme.bg
                    }
                }
            }

            // label and directory: a text field.
            Rectangle {
                visible: row.isText
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: Theme.fontSize + Theme.pad + 2 * Theme.border
                color: field.activeFocus ? Theme.bg : "transparent"
                border.width: Theme.border
                border.color: field.activeFocus ? Theme.accent : Theme.edge

                TextInput {
                    id: field

                    anchors.fill: parent
                    anchors.leftMargin: Theme.pad / 2
                    anchors.rightMargin: Theme.pad / 2
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    text: row.current
                    color: Theme.fg
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.bg
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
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

            // approvals: the two policies side by side, the chosen one inverted.
            Row {
                visible: row.kind === "approvals"
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.pad / 2

                PixelButton {
                    label: "auto"
                    toggled: row.modelData.profile !== undefined && row.modelData.profile.approvals === "auto"
                    onClicked: root.edit(row.modelData.id, { approvals: "auto" })
                }

                PixelButton {
                    label: "ask"
                    toggled: row.modelData.profile !== undefined && row.modelData.profile.approvals === "ask"
                    onClicked: root.edit(row.modelData.id, { approvals: "ask" })
                }
            }
        }
    }

    SettingNote {
        visible: root.problem !== ""
        text: root.problem
    }

    SettingRow {
        label: "profiles on this machine"
        onActivated: Agents.refreshAvailable()
        onClicked: Agents.refreshAvailable()

        PixelButton {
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

        PixelButton {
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
