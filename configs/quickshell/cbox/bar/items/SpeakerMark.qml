import QtQuick
import qs
import qs.deco

// The output as a mark (AudioItem): a speaker and the volume as a percentage.
//
//   playing    an accent speaker (one wave under half, two above) and the percentage
//   muted      the plain speaker and the percentage struck through, both quiet
//   no device  the plain speaker and "--", both quiet
//
// It only draws; the owner binds the state.
Row {
    id: root

    property bool hasOutput: true
    property bool muted: false
    // 0..1
    property real volume: 0

    readonly property bool quiet: !hasOutput || muted

    spacing: 10

    Icon {
        anchors.verticalCenter: parent.verticalCenter
        glyph: root.quiet ? "\uf026" : (root.volume < 0.5 ? "\uf027" : "\uf028")
        size: 17
        color: root.quiet ? Theme.mutedT : Theme.accT
    }

    RoleText {
        anchors.verticalCenter: parent.verticalCenter
        role: "value"
        font.strikeout: root.hasOutput && root.muted
        text: root.hasOutput ? Math.round(root.volume * 100) + "%" : "--"
        color: root.quiet ? Theme.mutedT : Theme.fg
    }
}
