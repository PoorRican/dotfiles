import QtQuick
import qs
import qs.deco

// The quiet button of the mockups' popup (Dismiss): the stair-cut box with an edge-coloured
// line and a secondary label, lighting up to the accent on hover. deco's Button has no such
// variant (its quiet one is an accent outline), so the panel keeps this one for the controls
// that are always on screen and must not shout. Same sizes, states and signals as Button.
//
//   GhostButton { label: "new"; onClicked: ... }
//   GhostButton { glyph: "\uf08d"; toggled: pinned }
Item {
    id: root

    property string label: ""
    // A Nerd Font glyph instead of a label.
    property string glyph: ""
    property bool toggled: false
    property bool danger: false
    property bool marked: false
    // No line until hovered, toggled or marked: a bare icon button.
    property bool flat: false

    signal clicked

    readonly property bool hot: root.enabled && mouse.containsMouse
    readonly property bool down: root.enabled && mouse.pressed
    readonly property color tone: root.danger ? Theme.urgent : Theme.accent
    readonly property color toneText: root.danger ? Theme.urgT : Theme.accT

    implicitWidth: root.glyph !== "" ? 28 : Math.ceil(caption.implicitWidth) + 28
    implicitHeight: 28

    CutShape {
        anchors.fill: parent
        stair: true
        cut: 4
        steps: 1
        fillColor: !root.enabled ? "transparent"
            : root.down ? (root.danger ? Theme.alpha(Theme.urgent, 0.28) : Theme.acc28)
            : root.toggled ? Theme.acc16
            : root.hot || root.marked ? (root.danger ? Theme.urg14 : Theme.acc10)
            : "transparent"
        frame: "secondary"
        lineColor: !root.enabled ? Theme.alpha(Theme.edge, 0.6)
            : root.toggled || root.hot || root.down ? root.tone
            : root.marked ? Theme.fg
            : root.flat ? "transparent"
            : Theme.edge

        Behavior on lineColor {
            ColorAnimation { duration: Theme.durFast }
        }
    }

    RoleText {
        id: caption

        x: Math.round((root.width - caption.implicitWidth) / 2 + caption.tracking / 2)
        y: Math.round((root.height - caption.implicitHeight) / 2) + (root.down ? 1 : 0)
        role: root.glyph !== "" ? "icon" : "button"
        text: root.glyph !== "" ? root.glyph : root.label
        color: !root.enabled ? Theme.mutedT
            : root.toggled || root.hot || root.down ? root.toneText
            : root.flat ? Theme.mutedT
            : Theme.fg2
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
