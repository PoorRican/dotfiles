import QtQuick
import qs

// A button: a stair-cut box with a tracked-capitals label.
//
//   Button { label: "apply"; kind: "primary"; onClicked: ... }   // solid accent
//   Button { label: "cancel" }                                    // quiet: accent outline
//   Button { label: "pin"; toggled: pinned }                      // lit up like primary while on
//   Button { label: "delete"; danger: true }                      // urgent instead of accent
//   Button { label: "\uf04b"; role: "icon" }                      // a Nerd Font glyph
//   Button { label: "dismiss"; kind: "ghost" }                    // ghost: edge line, secondary label, accent on hover
//
// States (all of them fills and one line; no glow, no halo): hover lifts the fill,
// pressed drops the label 1 px and lays a shade line along the top, disabled drops
// to the edge colour. `marked` is the keyboard cursor of a card that drives its
// buttons by key: a bright line.
//
// `size` is "compact" (28 px, the default: it fits the rows the shell's buttons sit
// in), "regular" (36 px, popups and actions) or "large" (44 px, the style board's
// button, with the 13 px label). Set `width` or `height` to override; the cut
// shrinks to one 4 px step below 28 px of height.
Item {
    id: root

    property string label: ""
    // "quiet" (accent outline), "primary" (solid) or "ghost": an edge-coloured line and a
    // secondary label that turn accent on hover, for the controls that are always on screen
    // and must not shout (the mockups' Dismiss).
    property string kind: "quiet"
    property bool toggled: false
    property bool danger: false
    property bool marked: false
    // Ghost only: no line until hovered, toggled or marked (a bare icon button).
    property bool flat: false
    property string size: "compact"
    // The type role of the label; "icon" for glyph labels.
    property string role: root.size === "large" ? "buttonLarge" : "button"

    signal clicked

    // The pointer state. Bound to the mouse; a style board or a test sets them to show a state.
    property bool hot: root.enabled && mouse.containsMouse
    property bool down: root.enabled && mouse.pressed
    readonly property bool ghost: root.kind === "ghost"
    // A toggled ghost button is only tinted; the others light up like primary.
    readonly property bool solid: root.kind === "primary" || (root.toggled && !root.ghost)
    readonly property bool small: root.height < 28

    // Tone: accent, or urgent when `danger`.
    readonly property color tone: root.danger ? Theme.urgent : Theme.accent
    readonly property color toneText: root.danger ? Theme.urgT : Theme.accT
    readonly property color toneDown: root.danger ? Theme.mix(Theme.urgent, 0.6, Theme.bg) : Theme.accentDim

    readonly property color fillColor: {
        if (!root.enabled)
            return root.solid ? Theme.alpha(Theme.edge, 0.5) : "transparent";
        if (root.solid)
            return root.down ? root.toneDown : (root.hot ? Theme.mix(root.tone, 0.78, Theme.fg) : root.tone);
        if (root.down)
            return root.danger ? Theme.alpha(Theme.urgent, 0.28) : Theme.acc28;
        if (root.ghost && root.toggled)
            return Theme.acc16;
        if (root.hot || root.marked)
            return root.danger ? Theme.urg14 : (root.ghost ? Theme.acc10 : Theme.acc16);
        return "transparent";
    }

    readonly property color lineColor: {
        if (!root.enabled)
            return root.ghost ? Theme.alpha(Theme.edge, 0.6) : Theme.edge;
        if (root.marked)
            return Theme.fg;
        if (root.solid)
            return root.down ? root.toneDown : (root.hot ? Theme.mix(root.tone, 0.78, Theme.fg) : root.tone);
        if (root.ghost)
            return root.toggled || root.hot || root.down ? root.tone : (root.flat ? "transparent" : Theme.edge);
        return root.tone;
    }

    readonly property color textColor: {
        if (!root.enabled)
            return Theme.mutedT;
        if (root.solid)
            return root.down ? Theme.fg : Theme.bg;
        if (root.ghost)
            return root.toggled || root.hot || root.down ? root.toneText : (root.flat ? Theme.mutedT : Theme.fg2);
        return root.down ? Theme.fg : root.toneText;
    }

    implicitWidth: Math.ceil(caption.implicitWidth) + (root.size === "large" ? 48 : 36)
    implicitHeight: root.size === "large" ? 44 : (root.size === "regular" ? 36 : 28)

    CutShape {
        anchors.fill: parent
        stair: true
        cut: root.small ? 4 : Theme.cutSmall
        steps: root.small ? 1 : Theme.stairSteps
        fillColor: root.fillColor
        frame: "secondary"
        lineColor: root.lineColor

        Behavior on lineColor {
            enabled: root.ghost

            ColorAnimation {
                duration: Theme.durFast
            }
        }
    }

    // The shade along the top of a pressed button.
    Rectangle {
        visible: root.down
        x: 6
        y: 1
        width: Math.max(0, root.width - 12)
        height: 1
        color: Theme.alpha(Theme.shadow, 0.6)
    }

    RoleText {
        id: caption

        // Tracking is added after the last glyph; shift back by half of it.
        x: Math.round((root.width - caption.implicitWidth) / 2 + caption.tracking / 2)
        y: Math.round((root.height - caption.implicitHeight) / 2) + (root.down ? 1 : 0)
        role: root.role
        text: root.label
        color: root.textColor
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
