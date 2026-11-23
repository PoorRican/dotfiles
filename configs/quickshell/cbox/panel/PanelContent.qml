pragma ComponentBehavior: Bound

import QtQuick
import QtQml
import qs
import qs.deco
import qs.agent
import qs.crt

// Everything inside the panel window: tab strip, pin/close buttons and one
// CrtSurface per tab. Switching tabs warms the new tab up while the old one
// lingers as a ghost; the tabs themselves contain no effect code.
//
// Keys (panel open): Alt+1..9 pick a tab, Ctrl+Tab next, Ctrl+Shift+Tab
// previous, Alt+0 pin. Alt+letters and Alt+arrows are left to Helix, which
// runs in the notes tab and binds them.
Item {
    id: root

    // One agent tab per profile, then the notes tab.
    property var profiles: Config.profiles
    // AgentSession per profile, same order. They live in the Agents singleton.
    property var sessions: Agents.sessions
    property int current: 0
    property bool panelOpen: false
    property bool pinned: false
    // { tabIndex: true } for tabs with a finished turn or a waiting request nobody looked at.
    property var unseen: ({})

    signal selectRequested(int index)
    signal pinToggled
    signal closeRequested

    readonly property int count: profiles.length + 1

    readonly property var tabs: {
        const list = [];
        for (let i = 0; i < profiles.length; ++i)
            list.push({ label: profiles[i].label });
        list.push({ label: "today" });
        return list;
    }

    property var _tabItems: ({})

    function registerTab(index: int, item: Item): void {
        _tabItems[index] = item;
    }

    // Give the current tab the keyboard (tab contract: focusInput()).
    function focusCurrent(): void {
        const item = _tabItems[current];
        if (item && typeof item.focusInput === "function")
            item.focusInput();
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
    }

    // Right edge of the panel.
    Rectangle {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Theme.border
        color: Theme.accentDim
        z: 1
    }

    Rectangle {
        id: header

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.rightMargin: Theme.border
        height: Theme.fontSize + 3 * Theme.pad
        color: Theme.bgAlt

        Row {
            id: tabRow

            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.leftMargin: Theme.pad
            anchors.topMargin: Theme.pad
            spacing: Theme.pad / 2

            Repeater {
                model: root.tabs

                delegate: Item {
                    id: tab

                    required property var modelData
                    required property int index

                    readonly property var session: root.sessions[index]
                    readonly property string agentState: session ? session.state : ""
                    readonly property bool current: root.current === index
                    readonly property bool isUnseen: root.unseen[index] === true
                    property int tick: 0

                    readonly property string glyph: agentState === "working" ? "|/-\\".charAt(tick % 4)
                        : agentState === "ready" ? "\u25cf"
                        : agentState === "error" ? "!"
                        : agentState === "connecting" ? "\u25cb"
                        : agentState === "stopped" ? "\u00b7"
                        : ""

                    readonly property color glyphColor: current ? Theme.bg
                        : agentState === "error" ? Theme.urgent
                        : agentState === "working" ? Theme.accent
                        : agentState === "ready" ? Theme.accentDim
                        : Theme.muted

                    width: tabLabel.implicitWidth + 2 * Theme.pad
                    height: tabRow.height

                    Timer {
                        running: tab.agentState === "working" && root.panelOpen
                        interval: 120
                        repeat: true
                        onTriggered: tab.tick += 1
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: tab.current ? Theme.accent : (tabMouse.containsMouse ? Theme.edge : "transparent")
                    }

                    RoleText {
                        id: tabLabel
                        anchors.centerIn: parent
                        color: tab.current ? Theme.bg : (tabMouse.containsMouse ? Theme.fg : Theme.muted)
                        text: (tab.glyph !== "" ? tab.glyph + " " : "") + tab.modelData.label + (tab.isUnseen ? " *" : "")
                    }

                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectRequested(tab.index)
                    }
                }
            }
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.pad / 2

            Button {
                label: "PIN"
                toggled: root.pinned
                onClicked: root.pinToggled()
            }

            Button {
                label: "X"
                onClicked: root.closeRequested()
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Theme.border
            color: Theme.edge
        }
    }

    Item {
        id: stack

        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.rightMargin: Theme.border
        anchors.bottom: parent.bottom

        Repeater {
            model: root.profiles

            delegate: CrtSurface {
                id: surface

                required property int index

                anchors.fill: parent
                shown: root.current === index

                AgentTab {
                    id: agentTab
                    anchors.fill: parent
                    active: root.panelOpen && surface.shown
                    session: root.sessions[surface.index] ?? null

                    Component.onCompleted: root.registerTab(surface.index, agentTab)
                }
            }
        }

        CrtSurface {
            id: notesSurface

            anchors.fill: parent
            shown: root.current === root.profiles.length

            NotesTab {
                id: notesTab
                anchors.fill: parent
                active: root.panelOpen && notesSurface.shown

                Component.onCompleted: root.registerTab(root.profiles.length, notesTab)
            }
        }
    }

    Instantiator {
        model: Math.min(root.count, 9)

        delegate: Shortcut {
            required property int index

            sequence: "Alt+" + (index + 1)
            enabled: root.panelOpen
            onActivated: root.selectRequested(index)
        }
    }

    Shortcut {
        sequence: "Ctrl+Tab"
        enabled: root.panelOpen
        onActivated: root.selectRequested((root.current + 1) % root.count)
    }

    Shortcut {
        sequences: ["Ctrl+Shift+Tab", "Ctrl+Backtab"]
        enabled: root.panelOpen
        onActivated: root.selectRequested((root.current + root.count - 1) % root.count)
    }

    Shortcut {
        sequence: "Alt+0"
        enabled: root.panelOpen
        onActivated: root.pinToggled()
    }
}
