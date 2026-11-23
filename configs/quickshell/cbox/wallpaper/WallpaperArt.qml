import QtQuick
import "art.mjs" as Art

// One wallpaper (art.mjs) drawn from `colors` at this item's size.
//
// The design is an SVG text. Qt's SVG loader rasterises it once, on a worker thread, and the scene
// graph keeps the result as one texture: nothing is tessellated or redrawn while the picture sits
// on screen. A new raster is made only when the name, the palette or the size changes, and the old
// one stays up until the new one is ready.
//
// The raster is requested at device pixels, explicitly: Qt scales a vector image by the pixel ratio
// only when its URL path ends in .svg, and a data URL does not, so a plain item-sized request would
// be drawn at logical size and stretched on a scaled screen.
Item {
    id: root

    // A name from Art.NAMES.
    property string name: "circuit"
    // { bg, bgAlt, edge, fg, muted, accent, accentDim, urgent } as hex strings; null draws nothing.
    property var colors: null

    // Device pixels per item pixel: the screen's scale.
    property real pixelRatio: 1

    // A raster is made only for a real size: width, height and the ratio each a positive, finite number
    // (a layer has no size until the compositor configures it) and at least Art.MIN_SIZE device pixels
    // a side. Until then nothing is rasterised, so no consumer asks for a 0x0 image.
    readonly property bool sized: isFinite(width) && isFinite(height) && isFinite(pixelRatio)
        && width > 0 && height > 0 && pixelRatio > 0
    readonly property int pixelWidth: sized ? Math.round(width * pixelRatio) : 0
    readonly property int pixelHeight: sized ? Math.round(height * pixelRatio) : 0
    readonly property bool ready: image.status === Image.Ready

    readonly property string markup: {
        if (!sized || colors === null || pixelWidth < Art.MIN_SIZE || pixelHeight < Art.MIN_SIZE || Art.NAMES.indexOf(name) < 0)
            return "";
        try {
            return Art.svg(name, colors, pixelWidth, pixelHeight);
        } catch (e) {
            console.warn("cbox wallpaper: " + e.message);
            return "";
        }
    }

    Image {
        id: image

        anchors.fill: parent
        source: root.markup === "" ? "" : "data:image/svg+xml;utf8," + encodeURIComponent(root.markup)
        sourceSize: Qt.size(root.pixelWidth, root.pixelHeight)
        fillMode: Image.Stretch
        asynchronous: true
        retainWhileLoading: true
        // The texture is the only copy worth keeping; the pixmap cache would hold a second one.
        cache: false
        mipmap: false
    }
}
