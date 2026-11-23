pragma ComponentBehavior: Bound

import QtQuick
import QtQml
import qs
import qs.deco
import qs.agent
import qs.crt

// Everything inside the panel window: the glass sheet (free floating, `margin` from the
// screen edges, the primary line pair, lit on its right edge), its tab strip with the pin
// and close buttons, and one tab per agent plus the notes tab, in the window's own pixels.
//
// The window is larger than the sheet by the room its soft shadow needs, and transparent
// outside the sheet (`sheetItem` is what takes the pointer). The sheet slides in from the
// left edge while its contents fade (the glass itself does not: the compositor blurs only
// pixels above Theme.blurAlphaThreshold, so a fading tint would switch its blur on half
// way), and leaves a little faster. Tabs cross-fade. The tabs themselves contain no
// effect code; each is wrapped in a CrtSurface for the CRT look, which is off by default.
//
// Keys (panel open): Alt+1..9 pick a tab, Ctrl+Tab next, Ctrl+Shift+Tab
// previous, Alt+0 pin. Alt+letters and Alt+arrows are left to Helix, which
// runs in the notes tab.
Item {
    id: root

    // One agent tab per profile, then the notes tab.
    property var profiles: Config.profiles
    // AgentSession per profile, same order. They live in the Agents singleton.
    property var sessions: Agents.sessions
    property int current: 0
    property bool panelOpen: false
    property bool pinned: false
    // The panel window has the keyboard.
    property bool focused: true
    // { tabIndex: true } for tabs with a finished turn or a waiting request nobody looked at.
    property var unseen: ({})

    signal selectRequested(int index)
    signal pinToggled
    signal closeRequested

    readonly property int count: profiles.length + 1

    // The gap between the sheet and the screen's edges.
    readonly property int margin: 12
    // The sheet, for the window's input region and the room its shadow needs.
    readonly property Item sheetItem: sheet
    readonly property real shadowRight: sheet.marginRight

    // 0 closed, 1 open: the slide and the fade of the contents. Opens at the base
    // duration, leaves at the fast one.
    property real shown: panelOpen ? 1 : 0

    Behavior on shown {
        NumberAnimation {
            duration: root.panelOpen ? Theme.durBase : Theme.durFast
            easing.type: Theme.easeOut
        }
    }

    // The window stays mapped until the sheet has left.
    readonly property bool alive: panelOpen || shown > 0

    // The primary pair marks a surface that has the keyboard, like the selected window's
    // border: always while the panel is an overlay (it takes the keyboard when it opens),
    // and while pinned only when it is where the keys go.
    readonly property bool framePrimary: !pinned || focused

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

    GlassSheet {
        id: sheet

        x: Math.round(root.margin - (1 - root.shown) * (root.margin + width + marginRight))
        y: root.margin
        width: Theme.panelWidth
        height: root.height - 2 * root.margin
        elevation: 2
        frame: "secondary"
        lit: "right"

        Item {
            id: inner

            anchors.fill: parent
            opacity: root.shown

            // The primary pair, over the glass's own rim: it fades in and out with the keyboard.
            CutShape {
                anchors.fill: parent
                frame: "primary"
                lit: "right"
                opacity: root.framePrimary ? 1 : 0

                Behavior on opacity {
                    NumberAnimation { duration: Theme.durFast; easing.type: Theme.easeOut }
                }
            }

            // ---- tab strip ----------------------------------------------------------

            Item {
                id: strip

                // The room for the tabs: between the sheet's padding.
                readonly property real avail: inner.width - 34 - 34
                readonly property real minGap: 18
                readonly property int n: root.tabs.length
                // Each tab's natural width, and their sum.
                readonly property var widths: {
                    const list = [];
                    for (let i = 0; i < tabRep.count; ++i) {
                        const item = tabRep.itemAt(i);
                        list.push(item ? item.natural : 0);
                    }
                    return list;
                }
                // When the tabs would not fit at the least gap, the longest ones shrink to a common
                // width (their labels elide) and the short ones stay whole.
                readonly property real cap: {
                    const room = avail - minGap * Math.max(0, n - 1);
                    const total = widths.reduce((a, w) => a + w, 0);
                    if (total <= room || total === 0)
                        return Infinity;
                    let lo = 0;
                    let hi = Math.max(...widths);
                    for (let k = 0; k < 24; ++k) {
                        const mid = (lo + hi) / 2;
                        if (widths.reduce((a, w) => a + Math.min(w, mid), 0) > room)
                            hi = mid;
                        else
                            lo = mid;
                    }
                    return Math.floor(lo);
                }
                readonly property real used: widths.reduce((a, w) => a + Math.min(w, cap), 0)
                readonly property real gap: n > 1 ? Math.min(64, Math.max(minGap, (avail - used) / (n - 1))) : 0
                readonly property Item selected: {
                    tabRep.count;
                    return tabRep.itemAt(root.current);
                }

                width: inner.width
                height: 67

                Row {
                    id: tabRow

                    x: 34
                    y: 20
                    height: 46
                    spacing: strip.gap

                    Repeater {
                        id: tabRep

                        model: root.tabs

                        delegate: Item {
                            id: tab

                            required property var modelData
                            required property int index

                            readonly property var session: root.sessions[index]
                            readonly property string agentState: session ? session.state : ""
                            readonly property bool isAgent: index < root.profiles.length
                            readonly property bool isCurrent: root.current === index
                            readonly property bool isUnseen: root.unseen[index] === true
                            // The state's mark sits in a slot of its own, so that a tab does not change width
                            // with the state: hollow ready, a working ripple, solid urgent.
                            readonly property int slot: isAgent ? 26 : 0
                            readonly property real natural: slot + label.implicitWidth + (isUnseen ? 14 : 0)

                            width: Math.ceil(Math.min(natural, strip.cap))
                            height: 46

                            DiamondMark {
                                visible: tab.isAgent && (tab.agentState === "ready" || tab.agentState === "connecting" || tab.agentState === "error")
                                x: 1
                                y: Math.round((tab.height - height) / 2)
                                kind: tab.agentState === "error" ? "solid" : "hollow"
                                size: tab.agentState === "error" ? 7 : 9
                                color: tab.agentState === "error" ? Theme.urgent
                                    : tab.agentState === "connecting" ? Theme.mutedT : Theme.accentDim
                            }

                            WorkingMark {
                                x: 0
                                y: Math.round((tab.height - height) / 2)
                                visible: tab.isAgent && tab.agentState === "working"
                                running: root.panelOpen
                                size: 6
                            }

                            RoleText {
                                id: label

                                x: tab.slot
                                y: Math.round((tab.height - implicitHeight) / 2)
                                width: Math.max(0, tab.width - tab.slot - (tab.isUnseen ? 14 : 0))
                                role: "tab"
                                elide: Text.ElideRight
                                color: tab.isCurrent ? Theme.accT
                                    : tabMouse.containsMouse ? Theme.fg
                                    : tab.agentState === "stopped" ? Theme.mutedT : Theme.fg2
                                text: tab.modelData.label

                                Behavior on color {
                                    ColorAnimation { duration: Theme.durFast }
                                }
                            }

                            // Something happened here while nobody was looking.
                            DiamondMark {
                                visible: tab.isUnseen
                                x: tab.slot + Math.min(label.implicitWidth, label.width) + 7
                                y: Math.round((tab.height - height) / 2) - 3
                                size: 6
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

                // The rule under the tabs.
                Rectangle {
                    x: 24
                    y: 66
                    width: inner.width - 48
                    height: 1
                    color: Theme.edge
                }

                // The selected tab's marker: the accent underline and the small diamond beneath it.
                Rectangle {
                    id: underline

                    x: strip.selected ? tabRow.x + strip.selected.x : 0
                    y: 65
                    width: strip.selected ? strip.selected.width : 0
                    height: 2
                    color: Theme.accent

                    Behavior on x {
                        enabled: root.shown === 1
                        NumberAnimation { duration: Theme.durBase; easing.type: Theme.easeOut }
                    }

                    Behavior on width {
                        enabled: root.shown === 1
                        NumberAnimation { duration: Theme.durBase; easing.type: Theme.easeOut }
                    }
                }

                DiamondMark {
                    x: underline.x + Math.round((underline.width - width) / 2)
                    y: 71
                    size: 7
                }

                // Pin and close sit in the band above the tabs, in the corner, where the
                // mockups leave the sheet bare.
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 24
                    y: 4
                    spacing: 2

                    Button {
                        kind: "ghost"
                        flat: true
                        width: 28
                        role: "icon"
                        label: "\uf08d"
                        toggled: root.pinned
                        onClicked: root.pinToggled()
                    }

                    Button {
                        kind: "ghost"
                        flat: true
                        width: 28
                        role: "icon"
                        label: "\uf00d"
                        onClicked: root.closeRequested()
                    }
                }
            }

            // ---- tabs -------------------------------------------------------------------

            Item {
                id: stack

                y: 67
                width: inner.width
                height: inner.height - 67

                Repeater {
                    model: root.profiles

                    delegate: Item {
                        id: slot

                        required property int index

                        readonly property bool isCurrent: root.current === index

                        anchors.fill: parent
                        z: isCurrent ? 1 : 0
                        opacity: isCurrent ? 1 : 0
                        visible: isCurrent || opacity > 0
                        enabled: isCurrent

                        Behavior on opacity {
                            NumberAnimation { duration: Theme.durFast; easing.type: Theme.easeOut }
                        }

                        CrtSurface {
                            id: surface

                            anchors.fill: parent
                            shown: slot.isCurrent || slot.opacity > 0

                            AgentTab {
                                id: agentTab

                                anchors.fill: parent
                                active: root.panelOpen && slot.isCurrent
                                session: root.sessions[slot.index] ?? null

                                Component.onCompleted: root.registerTab(slot.index, agentTab)
                            }
                        }
                    }
                }

                Item {
                    id: notesSlot

                    readonly property bool isCurrent: root.current === root.profiles.length

                    anchors.fill: parent
                    z: isCurrent ? 1 : 0
                    opacity: isCurrent ? 1 : 0
                    visible: isCurrent || opacity > 0
                    enabled: isCurrent

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.durFast; easing.type: Theme.easeOut }
                    }

                    CrtSurface {
                        id: notesSurface

                        anchors.fill: parent
                        shown: notesSlot.isCurrent || notesSlot.opacity > 0

                        NotesTab {
                            id: notesTab

                            anchors.fill: parent
                            active: root.panelOpen && notesSlot.isCurrent

                            Component.onCompleted: root.registerTab(root.profiles.length, notesTab)
                        }
                    }
                }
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
