pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import qs
import qs.bar
import qs.deco

// Hyprland workspaces 1 to 10, always shown (persistent): ten numerals in a row,
// 28 px cells 2 px apart. The tooltip names the workspace's purpose (`labels`). A click on a
// cell switches to the workspace.
//
//   active    the focused workspace: a solid accent cell with the stair cut and a
//             dark numeral, the one mass of colour in the row
//   urgent    a window there asks for attention: an urgent-tinted cell with a
//             1 px urgent outline, an urgent numeral and tick
//   occupied  it holds windows: a plain numeral over a small dimmed-accent tick
//   empty     a muted numeral
//   hover     a faint accent plate and an accent numeral
//
// Workspaces 1 and 4 use the scrolling layout (configs/hypr/hyprland.lua); the
// label of 4 ("d4 terminal") does not say so and is kept as it is.
BarItem {
    id: root

    interactive: false
    paddingLeft: 0
    paddingRight: 18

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
        spacing: 2

        Repeater {
            model: 10

            delegate: WorkspaceCell {
                id: cell

                required property int index

                readonly property var workspace: root.find(wsId)

                wsId: index + 1
                active: workspace !== null && workspace.focused
                urgent: workspace !== null && workspace.urgent && !active
                occupied: workspace !== null && workspace.toplevels.values.length > 0
                hot: cellMouse.containsMouse

                MouseArea {
                    id: cellMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.switchTo(cell.wsId)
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
