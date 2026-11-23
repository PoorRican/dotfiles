import QtQuick
import Quickshell
import qs
import qs.bar
import qs.deco
import qs.dropdown
import "calendar.js" as Cal

// The clock, which is the crown: in the middle of the bar, the time in the display
// numerals left of the centre line and the date in capitals right of it. Under them
// the bar's glass steps out into the crown (Bar.qml draws it, Deco.barOutline):
// two steps hanging 16 px below the bar, their line in the dimmed accent, a half-sun
// at the foot. Only the clock's own pixels are drawn here.
//
// On hover the half-sun grows and a fan of rays opens below it. A click opens the
// calendar drop-down (IPC name `calendar`), which is the same silhouette grown into
// a shaft; the half-sun is then bigger, with its thin arc, and the calendar's rays fan
// out under it. The tooltip has the date and the ISO week.
BarItem {
    id: root

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    padding: 0
    plate: false
    // The pointer's area is the whole crown, the strip and the 16 px under it.
    extendBottom: Theme.crown.depth
    tooltipOwner: crownBox
    tooltip: {
        const week = Cal.isoWeek(Cal.make(clock.date.getFullYear(), clock.date.getMonth(), clock.date.getDate()));
        return Qt.formatDateTime(clock.date, "ddd yyyy-MM-dd") + " W" + Cal.pad2(week.week);
    }

    readonly property real fan: root.hovered && !root.active ? 1 : 0

    Item {
        id: face

        width: 2 * Theme.crown.outerHalf
        height: Theme.barHeight

        // Where the tooltip hangs from: the crown's foot.
        Item {
            id: crownBox

            width: face.width
            height: Theme.barHeight + Theme.crown.depth
        }

        // The time, right-aligned to 24 px left of the centre line.
        Row {
            id: time

            x: face.width / 2 - 24 - width
            y: 3

            RoleText {
                role: "display"
                text: Qt.formatDateTime(clock.date, "HH")
                color: Theme.fg
            }

            RoleText {
                role: "display"
                text: ":"
                color: Theme.accT
            }

            RoleText {
                role: "display"
                text: Qt.formatDateTime(clock.date, "mm")
                color: Theme.fg
            }
        }

        // The date, in capitals, 24 px right of it.
        RoleText {
            x: face.width / 2 + 24
            y: 20
            role: "heading"
            text: Qt.formatDateTime(clock.date, "ddd d MMM")
            color: Theme.accT
        }

        // The half-sun at the crown's foot: small at rest, bigger with its thin arc
        // while the calendar is open (the calendar's rays fan out below it). It is drawn
        // here and not in the calendar because it rises above the shaft's top edge.
        Sunburst {
            x: face.width / 2 - 8
            y: Theme.barHeight + Theme.crown.depth
            width: 16
            height: 1
            rays: false
            arc: false
            discRadius: 8
            opacity: root.active || root.fan > 0 ? 0 : 1

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durFast
                    easing.type: Theme.easeOut
                }
            }
        }

        Sunburst {
            x: face.width / 2 - 22
            y: Theme.barHeight + Theme.crown.depth
            width: 44
            height: 1
            rays: false
            discRadius: 14
            arcRadius: 22
            visible: opacity > 0
            opacity: root.active ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durBase
                    easing.type: Theme.easeOut
                }
            }
        }

        // The fan under the crown, on hover.
        Sunburst {
            x: face.width / 2 - 172
            y: Theme.barHeight + Theme.crown.depth
            width: 344
            height: 172
            discRadius: 12
            innerRadius: 18
            arcRadius: 19
            rayLength: 170
            shortRayLength: 120
            visible: opacity > 0
            opacity: root.fan

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durBase
                    easing.type: Theme.easeOut
                }
            }
        }
    }

    dropDown: DropDown {
        id: calendar

        name: "calendar"
        kind: "shaft"
        implicitWidth: view.implicitWidth
        implicitHeight: view.implicitHeight
        focusItem: view

        CalendarView {
            id: view

            anchors.fill: parent
            opened: calendar.opened
        }
    }
}
