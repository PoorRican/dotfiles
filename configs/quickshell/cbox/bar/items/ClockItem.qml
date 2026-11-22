import QtQuick
import Quickshell
import qs
import qs.bar
import qs.dropdown
import "calendar.js" as Cal

// The time (HH:mm, like Waybar's clock). A click opens the calendar drop-down;
// the tooltip has the date and the ISO week.
BarItem {
    id: root

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    text: Qt.formatDateTime(clock.date, "HH:mm")
    textColor: Theme.accent
    tooltip: {
        const week = Cal.isoWeek(Cal.make(clock.date.getFullYear(), clock.date.getMonth(), clock.date.getDate()));
        return Qt.formatDateTime(clock.date, "ddd yyyy-MM-dd") + " W" + Cal.pad2(week.week);
    }

    dropDown: DropDown {
        id: calendar

        name: "calendar"
        implicitWidth: view.implicitWidth + 2 * Theme.border
        implicitHeight: view.implicitHeight + 2 * Theme.border
        focusItem: view

        CalendarView {
            id: view

            anchors.fill: parent
            opened: calendar.opened
        }
    }
}
