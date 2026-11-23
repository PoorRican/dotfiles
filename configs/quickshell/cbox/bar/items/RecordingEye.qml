import QtQuick
import qs
import qs.deco

// Drift's recording state as an eye (DriftItem). Each state has its own shape as well
// as its own colour:
//
//   recording    the open eye in the urgent colour
//   paused       the open eye in secondary text, no colour: Drift is there, not recording
//   unavailable  the eye struck through, in quiet text: there is no Drift to ask
//
// `glyph` is the one the status script printed (the open eye); it only draws.
Icon {
    id: root

    // "recording", "paused", "unavailable" or anything else (drawn like paused).
    property string state: "paused"
    property string eye: "\uf06e"

    glyph: state === "unavailable" ? "\uf070" : eye
    size: 17
    color: state === "recording" ? Theme.urgT : (state === "unavailable" ? Theme.mutedT : Theme.fg2)

    Behavior on color {
        ColorAnimation {
            duration: Theme.durBase
            easing.type: Theme.easeOut
        }
    }
}
