import QtQuick
import qs

// Plain text in the shell font: hinted native rendering, so small monospace
// text stays sharp on the pixel grid.
Text {
    color: Theme.fg
    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSize
    font.hintingPreference: Font.PreferFullHinting
    renderType: Text.NativeRendering
    textFormat: Text.PlainText
}
