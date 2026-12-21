pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.bar
import qs.deco
import qs.dropdown
import qs.wake
import "../../wake/wake.mjs" as W

// Keep awake, with Amphetamine's mark: the pill. Empty, idle locks the screen and turns
// it off as usual; full, in the accent, a session holds both off (wake/Wake.qml), and a
// session with an end has its countdown after the pill.
//
// A click opens the drop-down (IPC name `wake`): the time left, +15 min, +1 h and end,
// and the durations to start a session with. A right click starts a session of the
// last duration picked (Settings.wakeMinutes), or ends the one that runs.
BarItem {
    id: root

    readonly property string quickStart: Settings.wakeMinutes > 0 ? "for " + W.durationLabel(Settings.wakeMinutes) : "with no time limit"

    tooltip: !Wake.active ? "keep awake: off\nright click: keep awake " + root.quickStart
        : (Wake.timed ? "awake until " + Wake.endText + ", " + Wake.left + " left" : "awake, no time limit") + "\nright click: end"

    onRightClicked: event => Wake.toggle()

    Icon {
        anchors.verticalCenter: parent.verticalCenter
        name: Wake.active ? "pill-full" : "pill"
        color: !Wake.active ? root.tone
            : (root.hovered && !root.active ? Theme.mix(Theme.accent, 0.78, Theme.fg) : Theme.accent)
    }

    RoleText {
        id: countdown

        anchors.verticalCenter: parent.verticalCenter
        visible: Wake.timed
        // As wide as any time of the same shape, so the items to the left stay put.
        width: Math.ceil(shape.advanceWidth)
        role: "value"
        font.features: { "tnum": 1 }
        text: Wake.left
        color: Theme.fg
    }

    TextMetrics {
        id: shape

        font: countdown.font
        text: Wake.left.replace(/[0-9]/g, "0")
    }

    dropDown: DropDown {
        name: "wake"
        implicitWidth: content.implicitWidth
        implicitHeight: content.implicitHeight
        focusItem: content

        WakePanel {
            id: content

            anchors.fill: parent
        }
    }
}
