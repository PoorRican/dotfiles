import QtQuick
import qs
import qs.deco

// The notification bell as a mark (NotificationsItem): the bell, and on its shoulder a
// small badge with the count of unread notifications (nothing at zero).
//
//   normal   the bell in `tone`, an accent badge
//   dnd      do not disturb: the slashed bell, and a quiet badge
//   blocked  another daemon holds org.freedesktop.Notifications: the bell and an urgent
//            "!" badge
//
// It only draws; the owner binds the state.
Item {
    id: root

    property bool dnd: false
    property bool blocked: false
    property int unread: 0
    property color tone: Theme.fg

    width: 20
    height: 17

    Icon {
        glyph: root.dnd ? "\uf1f6" : "\uf0f3"
        size: 17
        color: root.tone
    }

    // The badge: the 4 px stair cut, the count in bold.
    Item {
        id: badge

        readonly property bool shown: root.blocked || root.unread > 0
        readonly property string label: root.blocked ? "!" : String(root.unread)

        x: 10
        y: -8
        width: Math.max(16, badgeText.implicitWidth + 8)
        height: 16
        visible: shown

        CutShape {
            anchors.fill: parent
            stair: true
            cut: 4
            steps: 1
            fillColor: root.blocked ? Theme.urgent : (root.dnd ? Theme.mutedT : Theme.accent)
        }

        RoleText {
            id: badgeText

            anchors.centerIn: parent
            role: "caption"
            font.weight: Font.Bold
            font.letterSpacing: 0
            text: badge.label
            color: Theme.bg
        }
    }
}
