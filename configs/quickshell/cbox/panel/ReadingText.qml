import QtQuick
import qs

// Reading text that can be selected with the mouse (RoleText cannot): a read-only
// TextEdit that takes its font from one of the type roles of Theme.roles, `body` by
// default. A TextEdit has no line height, so the lines sit at the font's own spacing.
TextEdit {
    id: root

    property string role: "body"

    readonly property var spec: Theme.roles[root.role] ?? Theme.roles.body

    // The colour of Markdown links (a TextEdit has no linkColor; the default blue is unreadable on dark glass).
    palette.link: Theme.accT

    readOnly: true
    selectByMouse: true
    persistentSelection: true
    wrapMode: TextEdit.Wrap
    color: Theme.fg
    selectionColor: Theme.accentDim
    selectedTextColor: Theme.bg
    font.family: root.spec.family
    font.pixelSize: root.spec.size
    font.weight: root.spec.weight
    font.letterSpacing: root.spec.spacing * root.spec.size
    font.hintingPreference: root.spec.hinted ? Font.PreferFullHinting : Font.PreferNoHinting
    renderType: root.spec.hinted ? TextEdit.NativeRendering : TextEdit.QtRendering
}
