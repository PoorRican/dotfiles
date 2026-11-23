pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.agent
import qs.bar

// One indicator per agent (Agents.sessions): its name and a mark for what it is
// doing (AgentChip). A click opens the side panel on that agent's tab.
BarItem {
    id: root

    interactive: false
    paddingLeft: 26
    paddingRight: 0

    visible: Agents.sessions.length > 0

    // The chip under the pointer, or null.
    property Item hoveredChip: null

    tooltipOwner: hoveredChip !== null ? hoveredChip : root
    tooltipWanted: hoveredChip !== null
    tooltip: hoveredChip !== null ? hoveredChip.tipText : ""

    Row {
        spacing: 10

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
