import QtQuick
import qs
import qs.bar
import qs.dropdown
import qs.notifications
import qs.panel

// The notification bell: how many notifications are unread (nothing at zero), a
// slashed bell while do-not-disturb is on, a red "!" when another daemon holds
// org.freedesktop.Notifications. Click opens the drawer (history, actions, clear;
// drop-down `notifications`); right click toggles do-not-disturb.
BarItem {
    id: root

    readonly property bool dnd: NotificationCenter.dnd
    readonly property int unread: NotificationCenter.unread
    readonly property bool blocked: NotificationCenter.blocked

    text: dnd ? "\uf1f6" : "\uf0f3"
    textColor: blocked ? Theme.urgent : (dnd ? Theme.muted : (unread > 0 ? Theme.accent : Theme.fg))

    tooltip: blocked
        ? NotificationCenter.otherName + " (pid " + NotificationCenter.otherPid + ") owns org.freedesktop.Notifications\nthis shell takes over when it exits"
        : (unread > 0 ? unread + " unread" : "no unread notifications") + (dnd ? "\ndo not disturb is on" : "") + "\nright click: do not disturb"

    onRightClicked: NotificationCenter.toggleDnd()

    PixelText {
        visible: root.blocked || root.unread > 0
        text: root.blocked ? "!" : String(root.unread)
        color: root.tone
    }

    dropDown: DropDown {
        id: dropDown

        name: "notifications"
        align: Qt.AlignRight
        implicitWidth: drawer.implicitWidth + 2 * Theme.border
        implicitHeight: drawer.implicitHeight + 2 * Theme.border
        focusItem: drawer

        NotificationDrawer {
            id: drawer

            anchors.fill: parent
            opened: dropDown.opened
            maxBodyHeight: Math.round((Desktop.screen !== null ? Desktop.screen.height : 1000) * 0.7)
        }
    }
}
