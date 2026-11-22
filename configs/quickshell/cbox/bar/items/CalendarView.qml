pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.panel
import "calendar.js" as Cal

// The calendar drop-down's content: one month as a grid (ISO week numbers on
// the left, Monday first), today filled in the accent colour, and a cursor day
// that the keys and the mouse move.
//
// Keys: arrows or h/j/k/l move the cursor by a day or a week (crossing into the
// next month shows it), PageUp/PageDown by a month, Shift+PageUp/PageDown by a
// year, Home or t go back to today. Esc is handled by the drop-down.
FocusScope {
    id: root

    // The drop-down is open; each time it opens the view returns to today.
    property bool opened: false

    readonly property int weekWidth: 36
    readonly property int cellWidth: 40
    readonly property int cellHeight: 28

    implicitWidth: weekWidth + 7 * cellWidth + 2 * Theme.pad
    implicitHeight: Theme.pad + header.height + weekdays.height + 6 * cellHeight + footer.height + Theme.pad

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    readonly property var today: Cal.make(clock.date.getFullYear(), clock.date.getMonth(), clock.date.getDate())

    // The highlighted day; its month is the month on show.
    property var cursor: Cal.make(2000, 0, 1)

    readonly property var rows: Cal.monthGrid(cursor.y, cursor.m)
    readonly property int todayWeek: Cal.isoWeek(today).week

    function moveDays(n: int): void {
        cursor = Cal.addDays(cursor, n);
    }

    function moveMonths(n: int): void {
        cursor = Cal.addMonths(cursor, n);
    }

    function goToday(): void {
        cursor = today;
    }

    onOpenedChanged: {
        if (opened)
            goToday();
    }

    Component.onCompleted: goToday()

    Keys.onPressed: event => {
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        event.accepted = true;
        switch (event.key) {
        case Qt.Key_Left:
        case Qt.Key_H:
            moveDays(-1);
            break;
        case Qt.Key_Right:
        case Qt.Key_L:
            moveDays(1);
            break;
        case Qt.Key_Up:
        case Qt.Key_K:
            moveDays(-7);
            break;
        case Qt.Key_Down:
        case Qt.Key_J:
            moveDays(7);
            break;
        case Qt.Key_PageUp:
            moveMonths(shift ? -12 : -1);
            break;
        case Qt.Key_PageDown:
            moveMonths(shift ? 12 : 1);
            break;
        case Qt.Key_Home:
        case Qt.Key_T:
            goToday();
            break;
        default:
            event.accepted = false;
        }
    }

    WheelHandler {
        onWheel: event => root.moveMonths(event.angleDelta.y > 0 ? -1 : 1)
    }

    Item {
        id: header

        x: Theme.pad
        y: Theme.pad
        width: parent.width - 2 * Theme.pad
        height: prevButton.implicitHeight + Theme.pad / 2

        PixelButton {
            id: prevButton
            anchors.left: parent.left
            label: "<"
            onClicked: root.moveMonths(-1)
        }

        PixelButton {
            id: nextButton
            anchors.left: prevButton.right
            anchors.leftMargin: Theme.pad / 2
            label: ">"
            onClicked: root.moveMonths(1)
        }

        PixelText {
            anchors.centerIn: parent
            text: Cal.MONTHS[root.cursor.m] + " " + root.cursor.y
            color: Theme.accent
        }

        PixelButton {
            anchors.right: parent.right
            label: "today"
            toggled: Cal.same(root.cursor, root.today)
            onClicked: root.goToday()
        }
    }

    Row {
        id: weekdays

        x: Theme.pad
        anchors.top: header.bottom
        height: Theme.fontSize + Theme.pad

        PixelText {
            width: root.weekWidth
            height: parent.height
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            text: "Wk"
            color: Theme.muted
        }

        Repeater {
            model: Cal.WEEKDAYS

            delegate: PixelText {
                required property string modelData
                required property int index

                width: root.cellWidth
                height: weekdays.height
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                color: index >= 5 ? Theme.accentDim : Theme.muted
            }
        }
    }

    Column {
        id: grid

        x: Theme.pad
        anchors.top: weekdays.bottom

        Repeater {
            model: 6

            delegate: Row {
                id: weekRow

                required property int index

                // The row as Cal.monthGrid() made it; rebinds when the month changes.
                readonly property var week: root.rows[weekRow.index]
                readonly property bool holdsToday: weekRow.week.days.some(day => Cal.same(day, root.today))

                PixelText {
                    width: root.weekWidth
                    height: root.cellHeight
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: Cal.pad2(weekRow.week.week)
                    color: weekRow.holdsToday ? Theme.accent : Theme.muted
                }

                Repeater {
                    model: 7

                    delegate: Item {
                        id: cell

                        required property int index

                        readonly property var day: weekRow.week.days[cell.index]
                        readonly property bool isToday: Cal.same(cell.day, root.today)
                        readonly property bool isCursor: Cal.same(cell.day, root.cursor)

                        width: root.cellWidth
                        height: root.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 1
                            color: cell.isToday ? Theme.accent : (dayMouse.containsMouse ? Theme.bgAlt : "transparent")
                            border.width: cell.isCursor ? Theme.border : 0
                            border.color: Theme.fg
                        }

                        PixelText {
                            anchors.centerIn: parent
                            text: cell.day.d
                            color: cell.isToday ? Theme.bg
                                : !cell.day.inMonth ? Theme.muted
                                : cell.index >= 5 ? Theme.accentDim
                                : Theme.fg
                        }

                        MouseArea {
                            id: dayMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.cursor = Cal.make(cell.day.y, cell.day.m, cell.day.d)
                        }
                    }
                }
            }
        }
    }

    PixelText {
        id: footer

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: grid.bottom
        height: Theme.fontSize + Theme.pad
        verticalAlignment: Text.AlignVCenter
        text: "arrows day  pgup/pgdn month  t today"
        color: Theme.muted
    }
}
