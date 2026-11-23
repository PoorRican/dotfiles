pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.agent
import qs.bar

// One indicator per agent (Agents.sessions): its name and a mark for what it is
// doing (AgentChip). A click opens the side panel on that agent's tab. The chips
// share the room the left row has left (Bar.leftRoom): with many or long names the
// names are cut, then dropped.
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

    readonly property int spacing: 10
    readonly property real room: BarState.window !== null ? BarState.window.leftRoom - root.x - root.paddingLeft : 100000
    readonly property real chipMax: Agents.sessions.length > 0 ? Math.max(0, (root.room - root.spacing * (Agents.sessions.length - 1)) / Agents.sessions.length) : 100000

    Row {
        spacing: root.spacing

        Repeater {
            model: Agents.sessions

            delegate: AgentChip {
                id: chip

                maxWidth: root.chipMax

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
