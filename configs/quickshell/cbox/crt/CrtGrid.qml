import QtQuick
import qs

// Faint scanline + aperture-grille overlay. Procedural, so it samples no
// texture; it only darkens a few pixel rows and columns by Theme.crtGrid and
// Theme.crtGrille. Sits above content and ignores the mouse.
ShaderEffect {
    id: root

    visible: Theme.crt && (Theme.crtGrid > 0 || Theme.crtGrille > 0)
    blending: true

    property vector2d size: Qt.vector2d(width, height)
    property real pitch: Math.max(2, Theme.crtGridPitch)
    property real scanline: Theme.crtGrid
    property real grille: Theme.crtGrille

    fragmentShader: Qt.resolvedUrl("../generated/shaders/grid.frag.qsb")
}
