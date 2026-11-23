pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.deco
import "calendar.js" as Cal

// The calendar drop-down's content: the crown of the clock grown into a shaft
// (mockup open-solid-gold.png). A compact sunburst behind the month's name, the
// year in the display numerals, one month as a grid (week numbers on the left,
// Monday first), today as a solid accent cell with the stair cut, Sundays in accent
// text, and a cursor day that the keys and the mouse move.
//
// It fills the shaft: DropDown kind "shaft", Theme.crown.shaftWidth wide, hanging
// from the crown's foot, so y 0 here is the horizon of the half-sun. It draws no
// glass of its own; the bar's polygon is the shaft.
//
// Keys: arrows or h/j/k/l move the cursor by a day or a week (crossing into the
// next month shows it), PageUp/PageDown by a month, Shift+PageUp/PageDown by a
// year, Home or t go back to today. Esc is handled by the drop-down.
FocusScope {
    id: root

    // The drop-down is open; each time it opens the view returns to today.
    property bool opened: false

    readonly property int weekWidth: 40
    readonly property int cellWidth: 40
    readonly property int cellHeight: 40
    readonly property int gridX: (Theme.crown.shaftWidth - weekWidth - 7 * cellWidth) / 2
    readonly property int gridY: 142

    implicitWidth: Theme.crown.shaftWidth
    implicitHeight: gridY + 6 * cellHeight + 62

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

    // The sun the crown's half-sun grew into, with its rays fanning under the month.
    Sunburst {
        x: 2
        width: Theme.crown.shaftWidth - 4
        height: 400
    }

    // The month and the year, centred. Tracking is added after the last glyph, so the
    // capitals sit half of it left of centre: the item is moved back by that.
    RoleText {
        x: tracking / 2
        y: 30
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        role: "heading"
        font.letterSpacing: 5
        text: Cal.MONTHS[root.cursor.m]
        color: Theme.accT
    }

    RoleText {
        x: tracking / 2
        y: 46
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        role: "numeral"
        text: String(root.cursor.y)
    }

    component NavButton: Item {
        id: nav

        property string glyph: ""
        signal clicked

        width: 34
        height: 34

        CutShape {
            anchors.fill: parent
            stair: true
            fillColor: navMouse.pressed ? Theme.acc28 : (navMouse.containsMouse ? Theme.acc10 : "transparent")
            frame: "secondary"
            lineColor: navMouse.pressed ? Theme.accent : (navMouse.containsMouse ? Theme.accentDim : Theme.edge)
        }

        Icon {
            anchors.centerIn: parent
            glyph: nav.glyph
            size: 15
            color: navMouse.containsMouse ? Theme.fg : Theme.fg2
        }

        MouseArea {
            id: navMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: nav.clicked()
        }
    }

    NavButton {
        x: 22
        y: 54
        glyph: "\uf104"
        onClicked: root.moveMonths(-1)
    }

    NavButton {
        x: root.width - 22 - width
        y: 54
        glyph: "\uf105"
        onClicked: root.moveMonths(1)
    }

    // The weekday heads and the two rules of the grid.
    Item {
        id: heads

        x: root.gridX
        y: 112
        width: root.weekWidth + 7 * root.cellWidth
        height: 22

        RoleText {
            width: root.weekWidth
            height: parent.height
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            role: "caption"
            font.letterSpacing: 1
            text: "Wk"
            color: Theme.mutedT
        }

        Repeater {
            model: Cal.WEEKDAYS_SHORT

            delegate: RoleText {
                required property string modelData
                required property int index

                x: root.weekWidth + index * root.cellWidth
                width: root.cellWidth
                height: heads.height
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                role: "caption"
                font.letterSpacing: 1
                text: modelData
                color: index === 6 ? Theme.accT : Theme.fg2
            }
        }
    }

    Rectangle {
        x: root.gridX + 8
        y: 134
        width: root.weekWidth + 7 * root.cellWidth - 16
        height: 1
        color: Theme.edge
    }

    Rectangle {
        x: root.gridX + root.weekWidth - 1
        y: root.gridY + 4
        width: 1
        height: 6 * root.cellHeight - 8
        color: Theme.edge
    }

    Column {
        id: grid

        x: root.gridX
        y: root.gridY

        Repeater {
            model: 6

            delegate: Row {
                id: weekRow

                required property int index

                // The row as Cal.monthGrid() made it; rebinds when the month changes.
                readonly property var week: root.rows[weekRow.index]
                readonly property bool holdsToday: weekRow.week.days.some(day => Cal.same(day, root.today))

                RoleText {
                    width: root.weekWidth
                    height: root.cellHeight
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    role: "label"
                    font.letterSpacing: 0.5
                    text: Cal.pad2(weekRow.week.week)
                    color: weekRow.holdsToday ? Theme.accT : Theme.mutedT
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

                        // Today is the one solid cell; the pointer lifts any other to a faint
                        // plate; the cursor (keys and mouse) is a line round the cell.
                        CutShape {
                            x: 1
                            y: 3
                            width: root.cellWidth - 2
                            height: root.cellHeight - 6
                            stair: true
                            fillColor: cell.isToday ? Theme.accent : (dayMouse.containsMouse ? Theme.acc10 : "transparent")
                            frame: cell.isCursor ? "secondary" : "none"
                            lineColor: cell.isToday ? Theme.fg : Theme.accT
                        }

                        RoleText {
                            anchors.centerIn: parent
                            role: "value"
                            font.weight: cell.isToday ? Font.Bold : Font.Normal
                            text: cell.day.d
                            opacity: cell.day.inMonth ? 1 : 0.5
                            color: cell.isToday ? Theme.bg
                                : !cell.day.inMonth ? Theme.mutedT
                                : cell.index === 6 ? Theme.accT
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

    // What the keys do, and the way back to today.
    RoleText {
        x: 20
        y: root.gridY + 6 * root.cellHeight + 18
        height: todayButton.height
        verticalAlignment: Text.AlignVCenter
        role: "caption"
        text: "arrows day · pgup/dn month"
        color: Theme.mutedT
    }

    Button {
        id: todayButton

        x: root.width - 20 - width
        y: root.gridY + 6 * root.cellHeight + 18
        label: "today"
        toggled: Cal.same(root.cursor, root.today)
        onClicked: root.goToday()
    }
}
