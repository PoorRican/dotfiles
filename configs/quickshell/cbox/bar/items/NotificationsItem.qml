import QtQuick
import qs
import qs.bar
import qs.dropdown
import qs.notifications
import qs.deco

// The notification bell: how many notifications are unread (a small accent badge
// on its shoulder, nothing at zero), a slashed bell while do-not-disturb is on
// (quiet, its badge quiet too), an urgent "!" badge on an urgent bell when another
// daemon holds org.freedesktop.Notifications. Click opens the drawer (history,
// actions, clear; drop-down `notifications`); right click toggles do-not-disturb.
BarItem {
    id: root

    // The bell and the gear are a pair, closer than the other items.
    paddingRight: 8

    readonly property bool dnd: NotificationCenter.dnd
    readonly property int unread: NotificationCenter.unread
    readonly property bool blocked: NotificationCenter.blocked

    textColor: blocked ? Theme.urgT : (dnd ? Theme.mutedT : Theme.fg)

    tooltip: blocked
        ? NotificationCenter.otherName + " (pid " + NotificationCenter.otherPid + ") owns org.freedesktop.Notifications\nthis shell takes over when it exits"
        : (unread > 0 ? unread + " unread" : "no unread notifications") + (dnd ? "\ndo not disturb is on" : "") + "\nright click: do not disturb"

    onRightClicked: NotificationCenter.toggleDnd()

    BellMark {
        dnd: root.dnd
        blocked: root.blocked
        unread: root.unread
        tone: root.tone
    }

    dropDown: DropDown {
        id: dropDown

        name: "notifications"
        implicitWidth: drawer.implicitWidth
        implicitHeight: drawer.implicitHeight
        focusItem: drawer

        NotificationDrawer {
            id: drawer

            anchors.fill: parent
            opened: dropDown.opened
            maxBodyHeight: Math.round((Desktop.screen !== null ? Desktop.screen.height * 0.7 : 700))
        }
    }
}
