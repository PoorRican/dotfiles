import QtQuick
import qs
import qs.deco

// The microphone's state as a mark (AudioItem), a 28 px box:
//
//   live    the plain microphone in secondary text
//   muted   the struck-through microphone in urgent on an urgent-tinted stair-cut cell:
//           the user did it, and the cell is what the urgent workspace and the error
//           agent also wear
//   none    the struck-through microphone alone, quiet and dimmed: there is no input
//           device at all, which is a fact and not a state to act on, so it has no
//           cell and no colour
//
// It only draws; the owner binds the state and the pointer.
Item {
    id: root

    // "live", "muted" or "none".
    property string state: "live"
    property bool hot: false

    width: 28
    height: 28

    CutShape {
        anchors.fill: parent
        visible: root.state === "muted"
        stair: true
        fillColor: Theme.urg14
        frame: "secondary"
        lineColor: Theme.urgent
    }

    Icon {
        anchors.centerIn: parent
        glyph: root.state === "live" ? "\uf130" : "\uf131"
        color: root.state === "muted" ? Theme.urgT
            : root.state === "none" ? Theme.mutedT
            : (root.hot ? Theme.fg : Theme.fg2)
        opacity: root.state === "none" ? 0.7 : 1
    }
}
