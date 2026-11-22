pragma Singleton

import QtQuick
import Quickshell

// Facts about the desktop the bar, its drop-downs and the side panel share.
Singleton {
    id: root

    // The widest screen: the 3440x1440 monitor. The bar and every drop-down open
    // there, like the side panel.
    readonly property var screen: {
        const screens = Quickshell.screens;
        let best = null;
        for (let i = 0; i < screens.length; ++i) {
            if (best === null || screens[i].width > best.width)
                best = screens[i];
        }
        return best;
    }

    // The side panel (panel/Panel.qml). shell.qml sets it, so bar code can call
    // it through QML instead of through `quickshell ipc`.
    property var sidePanel: null

    // Opens the side panel on the tab of agent `agentId` (a Config.profiles id).
    function openAgentTab(agentId: string): void {
        if (sidePanel === null) {
            console.warn("cbox Desktop: no side panel to open agent tab '" + agentId + "'");
            return;
        }
        sidePanel.showTab(agentId);
    }
}
