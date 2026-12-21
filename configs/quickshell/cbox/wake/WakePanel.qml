pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.audio
import qs.deco
import qs.display
import "wake.mjs" as W

// The keep-awake drop-down's content (bar/items/WakeItem.qml, IPC name `wake`): the
// pill and the session's time left, a bar of what is still to run, +15 min, +1 h and
// end while a session runs, and the durations to start one with. Picking a duration
// while a session runs starts it over from now.
//
// The content of a drop-down: no background and no frame (the drop-down's glass is
// behind it); it pads itself like the capture drop-down and lays out in 440 px.
FocusScope {
    id: root

    readonly property int panelWidth: 440

    implicitWidth: panelWidth
    implicitHeight: column.y + column.implicitHeight + 26

    focus: true

    // What idle does without a session, from the timers the display settings edit.
    readonly property string idleText: IdleTimers.lockMinutes > 0 && IdleTimers.displayMinutes > 0
        ? "Idle locks the screen after " + IdleTimers.lockMinutes + " min and turns it off after " + IdleTimers.displayMinutes + "."
        : "Idle locks the screen, then turns it off."

    Column {
        id: column

        x: 14
        y: 18
        width: root.panelWidth - 28

        PanelCaption {
            text: "keep awake"
            aside: !Wake.active ? "off" : (Wake.timed ? "on" : "on, no limit")
            asideColor: Wake.active ? Theme.accT : Theme.mutedT
        }

        // The pill, large, and the time left: the countdown in the display numerals,
        // and when it ends.
        Item {
            width: column.width
            height: 88

            Icon {
                x: 22
                anchors.verticalCenter: parent.verticalCenter
                name: Wake.active ? "pill-full" : "pill"
                size: 40
                color: Wake.active ? Theme.accent : Theme.mutedT
            }

            Column {
                x: 86
                width: parent.width - x - 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                RoleText {
                    role: Wake.timed ? "numeral" : "title"
                    // Every digit equally wide: the countdown does not wobble.
                    font.features: { "tnum": 1 }
                    text: Wake.timed ? Wake.left : (Wake.active ? "No time limit" : "Off")
                    color: Wake.active ? Theme.fg : Theme.fg2
                }

                RoleText {
                    width: parent.width
                    role: "note"
                    wrapMode: Text.WordWrap
                    text: Wake.timed ? "left, ends at " + Wake.endText
                        : Wake.active ? "on since " + Wake.startText + ", until you end it"
                        : root.idleText
                    color: Theme.mutedT
                }
            }
        }

        // How much of the session is still to run.
        Item {
            visible: Wake.timed
            width: column.width
            height: 10

            Rectangle {
                x: 12
                y: 4
                width: parent.width - 24
                height: 1
                color: Theme.edge
            }

            Rectangle {
                x: 12
                y: 3
                width: Math.round((parent.width - 24) * Wake.share)
                height: 3
                color: Theme.accent
            }
        }

        Item {
            visible: Wake.active
            width: column.width
            height: 46

            Row {
                x: 12
                y: 12
                spacing: 8
                visible: Wake.timed

                Button {
                    label: "+15 min"
                    kind: "ghost"
                    onClicked: Wake.extend(15)
                }

                Button {
                    label: "+1 h"
                    kind: "ghost"
                    onClicked: Wake.extend(60)
                }
            }

            Button {
                x: parent.width - 12 - width
                y: 12
                label: "end"
                onClicked: Wake.stop()
            }
        }

        PanelRule {}

        PanelCaption {
            text: "duration"
        }

        // The durations, four to a row; the one the running session was started with is lit.
        Grid {
            x: 12
            columns: 4
            spacing: 8

            Repeater {
                model: W.PRESETS

                delegate: Button {
                    required property int modelData

                    width: Math.floor((column.width - 24 - 3 * 8) / 4)
                    label: modelData > 0 ? W.durationLabel(modelData) : "\u221e"
                    role: modelData > 0 ? "button" : "icon"
                    kind: "ghost"
                    toggled: Wake.active && Wake.preset === modelData
                    onClicked: Wake.start(modelData)
                }
            }
        }

        Item {
            width: 1
            height: 14
        }

        PanelNote {
            text: "While a session runs, idle neither locks the screen nor turns it off. A right click on the pill starts "
                + (Settings.wakeMinutes > 0 ? W.durationLabel(Settings.wakeMinutes) : "a session with no limit")
                + ", or ends the session. Restarting the shell ends it too."
        }
    }
}
