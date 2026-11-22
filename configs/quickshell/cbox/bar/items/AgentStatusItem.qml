pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.agent
import qs.bar

// One compact indicator per agent (Agents.sessions): idle, working, error, or
// waiting for the user. A click opens the side panel on that agent's tab.
BarItem {
    id: root

    interactive: false
    padding: Theme.pad / 2

    visible: Agents.sessions.length > 0

    // The chip under the pointer, or null.
    property Item hoveredChip: null

    tooltipOwner: hoveredChip !== null ? hoveredChip : root
    tooltipWanted: hoveredChip !== null
    tooltip: hoveredChip !== null ? hoveredChip.tipText : ""

    Row {
        Repeater {
            model: Agents.sessions

            delegate: AgentChip {
                id: chip

                required property var modelData

                session: chip.modelData

                onHoveredChanged: {
                    if (hovered)
                        root.hoveredChip = chip;
                    else if (root.hoveredChip === chip)
                        root.hoveredChip = null;
                }

                onClicked: Desktop.openAgentTab(chip.modelData.agentId)
            }
        }
    }
}
