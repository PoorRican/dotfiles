pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import "frames.mjs" as Logic
import "../wallpaper/art.mjs" as Art

// The overlay of one screen: a layer over the windows (above them, below the bar, the panel and every popup that opens later) that
// draws what Hyprland cannot draw for the windows of this screen. It takes no pointer and no keyboard, reserves no space, and
// is transparent everywhere else. Its namespace ends in -edge, so the compositor's rule for click-through helper surfaces
// (blur off, configs/hypr/hyprland.lua) applies: a blur pass over a whole screen is not paid for a few lines.
//
// The compositor hides a Top layer that was mapped before a window went fullscreen, so nothing is drawn over a fullscreen
// window; Logic.layout() draws nothing on a monitor with a fullscreen window as well, for the case where it does not.
PanelWindow {
    id: win

    required property var modelData
    required property var tracker
    // The overlay is on (Settings.frameAccents, framePlates or frameCuts). Off, the layer stays mapped as a 1 x 1 surface that
    // draws nothing: surfaces of one layer stack in the order they were mapped, so a layer that was unmapped and mapped again
    // (the three settings turned off and one on again) would lie over the bar and its drop-downs.
    property bool active: true

    screen: win.modelData
    anchors {
        top: win.active
        bottom: win.active
        left: win.active
        right: win.active
    }
    implicitWidth: win.active ? 0 : 1
    implicitHeight: win.active ? 0 : 1
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    // An empty input region: every pointer event goes through.
    mask: Region {}

    WlrLayershell.namespace: "cbox-frames-edge"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // ---- the wallpaper behind the windows ---------------------------------------------------------

    // The cut corners are painted with the wallpaper. The wallpaper's own surface (wallpaper/) draws the SVG of art.mjs for the
    // palette at device pixels; this is the same SVG at the same size, so a texel of it is exactly the pixel the wallpaper has
    // there (measured on the rig: every pixel of every wedge equals the wallpaper's, bar the 16 the cut line covers). A second
    // raster costs one texture of the screen's size, and the cuts are off when there is no wallpaper surface at all
    // (Settings.wallpaper "none").
    readonly property bool cutsOn: Settings.frameCuts && Settings.wallpaper !== "none" && Theme.paletteLoaded
    readonly property real ratio: win.screen !== null ? win.screen.devicePixelRatio : 1
    readonly property int pixelWidth: Math.round(win.width * win.ratio)
    readonly property int pixelHeight: Math.round(win.height * win.ratio)

    Image {
        id: wallTexture

        width: win.width
        height: win.height
        visible: false
        source: win.cutsOn && win.pixelWidth >= 16 && win.pixelHeight >= 16 && Art.NAMES.indexOf(Settings.wallpaper) >= 0
            ? "data:image/svg+xml;utf8," + encodeURIComponent(Art.svg(Settings.wallpaper, Theme.palette, win.pixelWidth, win.pixelHeight)) : ""
        sourceSize: Qt.size(win.pixelWidth, win.pixelHeight)
        fillMode: Image.Stretch
        asynchronous: true
        retainWhileLoading: true
        cache: false
    }

    // The texture is there once the first raster has arrived, and stays while a new one (a palette change) is made.
    property bool wallReady: false

    Connections {
        target: wallTexture

        function onStatusChanged(): void {
            if (wallTexture.status === Image.Ready)
                win.wallReady = true;
        }

        function onSourceChanged(): void {
            if (wallTexture.source.toString() === "")
                win.wallReady = false;
        }
    }

    // ---- the layout ----------------------------------------------------------------------------------

    readonly property var monitor: {
        const list = win.tracker.monitors;
        for (let i = 0; i < list.length; ++i) {
            if (win.screen !== null && list[i].name === win.screen.name)
                return list[i];
        }
        return null;
    }

    // The plate is as wide as its text: the width of each text in the type role the plates are set in. The widths are measured
    // when the set of texts changes, in a handler: measuring writes to the metrics item, which a binding that reads the width must
    // not do (the layout would depend on a value it changes while it is being worked out).
    TextMetrics {
        id: metrics

        font.family: Theme.roles.label.family
        font.pixelSize: Theme.roles.label.size
        font.weight: Theme.roles.label.weight
        font.letterSpacing: Theme.roles.label.spacing * Theme.roles.label.size
        font.capitalization: Font.AllUppercase
    }

    readonly property var plateTexts: Logic.plateTexts(win.tracker.windows)
    property var widths: ({})

    onPlateTextsChanged: win.measureAll()
    Component.onCompleted: win.measureAll()

    function measureAll(): void {
        const known = win.widths;
        const map = {};
        let changed = false;
        for (const text of win.plateTexts) {
            if (known[text] === undefined) {
                metrics.text = text;
                map[text] = metrics.width;
                changed = true;
            } else {
                map[text] = known[text];
            }
        }
        if (changed || Object.keys(known).length !== Object.keys(map).length)
            win.widths = map;
    }

    // A text that has not been measured yet is taken at the average width of a tracked capital; the measured width replaces it
    // in the next pass.
    function measure(text: string): real {
        const width = win.widths[text];
        return width !== undefined ? width : text.length * 9.5;
    }

    readonly property var computed: win.monitor === null ? [] : Logic.layout(win.tracker.windows, win.monitor, {
        selected: win.tracker.selected,
        clockY: Theme.barHeight / 2,
        crown: Theme.crown,
        accents: Settings.frameAccents,
        plates: Settings.framePlates,
        cuts: Settings.frameCuts,
        wallpaper: win.wallReady && win.cutsOn
    }, win.measure)

    // What an item shows for the instant between its window's going and its own being deleted: nothing.
    readonly property var blank: ({
        address: "",
        box: { x: 0, y: 0, w: 0, h: 0 },
        selected: false,
        angle: 30,
        cut: 0,
        corners: { tl: false, tr: false, br: false, bl: false },
        accents: false,
        plate: null
    })

    // The windows drawn, bottom to top, and the entry of each. A reading makes a new layout every time, and nearly always the same
    // one: the items are given a new entry only when something in it differs, and the Repeater a new list of addresses only when
    // the set (or its order) differs, so the items live through every reading and nothing is drawn again for nothing.
    property var addresses: []
    property var byAddress: ({})
    property string _layout: ""

    onComputedChanged: {
        const json = JSON.stringify(win.computed);
        if (json === win._layout)
            return;
        win._layout = json;
        const map = {};
        for (const e of win.computed)
            map[e.address] = e;
        const list = win.computed.map(e => e.address);
        // Items that are created look their entry up at once, and items that are destroyed must not look it up again: the map
        // holds the old and the new entries while the list changes, then only the new.
        win.byAddress = Object.assign({}, win.byAddress, map);
        if (list.join() !== win.addresses.join())
            win.addresses = list;
        win.byAddress = map;
    }

    Repeater {
        model: win.addresses

        delegate: WindowFrame {
            id: frame

            required property string modelData

            entry: win.byAddress[frame.modelData] ?? win.blank
            held: win.tracker.held[frame.modelData] === true
            wall: win.wallReady && win.cutsOn ? wallTexture : null
        }
    }
}
