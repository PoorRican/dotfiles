pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import qs
import qs.bar
import qs.panel

// Hyprland workspaces 1 to 10, always shown (persistent), as Waybar's strip of
// custom/ws1..ws10 did: the digit is the key of the workspace (10 shows "0"), a
// dot separates 1-5 from 6-10, and the tooltip is the label Waybar gave it. A
// click switches to the workspace.
//
//   active    the focused workspace: dark on accent
//   urgent    a window there asks for attention: dark on the urgent colour
//   occupied  it holds windows: normal text on the raised strip colour
//   empty     muted on the bar colour
//
// Workspaces 1 and 4 use the scrolling layout (configs/hypr/hyprland.lua);
// Waybar's labels do not say so for 4 ("d4 terminal") and this keeps them.
BarItem {
    id: root

    interactive: false
    padding: Theme.pad / 2

    readonly property var labels: ["d1 scrolling", "d2 browser", "d3 reading/research", "d4 terminal",
        "d5 ide", "d6 generic", "d7 generic", "d8 wiki", "d9 generic", "d0 generic"]

    // The workspace cell under the pointer, or null.
    property Item hoveredCell: null

    tooltipOwner: hoveredCell !== null ? hoveredCell : root
    tooltipWanted: hoveredCell !== null
    tooltip: hoveredCell !== null ? labels[hoveredCell.wsId - 1] : ""

    // The Hyprland workspace with this id, or null while it does not exist.
    function find(id: int): var {
        const all = Hyprland.workspaces.values;
        for (let i = 0; i < all.length; ++i) {
            if (all[i].id === id)
                return all[i];
        }
        return null;
    }

    // Switch to workspace `id` (which may not exist yet). In Lua mode Hyprland takes
    // the same dispatcher the key bindings in hyprland.lua use.
    function switchTo(id: int): void {
        Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.focus({ workspace = " + id + " })" : "workspace " + id);
    }

    Row {
        Repeater {
            model: 10

            delegate: Row {
                id: slot

                required property int index

                readonly property int wsId: index + 1

                // A dot between the two halves.
                Item {
                    visible: slot.wsId === 6
                    width: visible ? dot.implicitWidth + Theme.pad : 0
                    height: Theme.barHeight - Theme.border - 6

                    PixelText {
                        id: dot
                        anchors.centerIn: parent
                        text: "\u00b7"
                        color: Theme.accentDim
                    }
                }

                Item {
                    id: cell

                    readonly property int wsId: slot.wsId
                    readonly property var workspace: root.find(slot.wsId)
                    readonly property bool isActive: workspace !== null && workspace.focused
                    readonly property bool isUrgent: workspace !== null && workspace.urgent && !isActive
                    readonly property bool isOccupied: workspace !== null && workspace.toplevels.values.length > 0
                    readonly property bool hot: cellMouse.containsMouse

                    width: Math.max(Theme.fontSize + Theme.pad, label.implicitWidth + Theme.pad)
                    height: Theme.barHeight - Theme.border - 6

                    Rectangle {
                        anchors.fill: parent
                        color: cell.isActive ? Theme.accent
                            : cell.isUrgent ? Theme.urgent
                            : cell.isOccupied ? Theme.bgAlt
                            : Theme.bg
                    }

                    // Hover and active underline.
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: Theme.border
                        visible: cell.hot || cell.isActive
                        color: Theme.accent
                    }

                    PixelText {
                        id: label
                        anchors.centerIn: parent
                        text: String(slot.wsId % 10)
                        color: cell.isActive || cell.isUrgent ? Theme.bg
                            : cell.hot ? Theme.accent
                            : cell.isOccupied ? Theme.fg
                            : Theme.muted
                    }

                    MouseArea {
                        id: cellMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.switchTo(slot.wsId)
                        onContainsMouseChanged: {
                            if (containsMouse)
                                root.hoveredCell = cell;
                            else if (root.hoveredCell === cell)
                                root.hoveredCell = null;
                        }
                    }
                }
            }
        }
    }
}
