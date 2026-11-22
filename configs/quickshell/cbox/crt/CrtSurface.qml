pragma ComponentBehavior: Bound

import QtQuick
import qs

// CRT wrapper. Put any content inside; it needs no effect code of its own.
//
//   warm-up   when `shown` becomes true the content appears dim and low
//             contrast and settles to full contrast in Theme.crtSteps steps
//   ghosting  when `shown` becomes false the content is not removed: it lingers
//             and decays (opacity and a growing smear) in Theme.crtSteps steps,
//             then `alive` turns false
//   slide     optional (`slide: true`): the content moves in from / out to an
//             edge (`slideFrom`: "left", the default, or "top") in the same hard steps
//   grid      optional (`grid: true`): faint scanline/aperture-grille overlay
//
// All motion is discrete: `_step` ticks every Theme.crtStepMs, nothing is
// eased. While settled, the content is drawn directly (no offscreen layer, no
// shader), so text stays sharp. Theme.crt = false skips all of it.
Item {
    id: root

    default property alias content: holder.data

    // Drives warm-up (true) and ghost decay (false).
    property bool shown: true

    // Warm up when created shown. Off by default so tabs that exist from the
    // start do not flash.
    property bool animateInitial: false

    // Move in from / out to an edge as part of warm-up / decay.
    property bool slide: false

    // The edge `slide` uses: "left" or "top".
    property string slideFrom: "left"

    // Draw the scanline/grille overlay above the content.
    property bool grid: false

    // "settled" | "warming" | "fading" | "gone"
    readonly property string phase: _phase

    // true until a ghost has fully decayed; hold windows and layers open while it is.
    readonly property bool alive: _phase !== "gone"

    readonly property bool busy: _phase === "warming" || _phase === "fading"

    readonly property int steps: Math.max(1, Theme.crtSteps)

    property string _phase: shown ? "settled" : "gone"
    property int _step: 0
    property bool _ready: false

    // 1 = full contrast.
    readonly property real warmLevel: _phase === "warming"
        ? Theme.crtWarmStart + (1 - Theme.crtWarmStart) * _step / steps
        : 1

    readonly property real ghostOpacity: _phase === "fading"
        ? Math.pow(1 - _step / steps, Theme.crtGhostDecay)
        : 1

    readonly property real smear: _phase === "fading" ? Theme.crtGhostSmear * _step / steps : 0

    // Slide progress, 1 = fully in. Never 0 while visible, so the first
    // step already shows a strip of content.
    readonly property real progress: _phase === "warming" ? (_step + 1) / (steps + 1)
        : _phase === "fading" ? 1 - _step / (steps + 1)
        : _phase === "gone" ? 0
        : 1

    // Ghosts draw above whatever is being switched in underneath them.
    z: _phase === "fading" ? 10 : 0

    function _begin(phase: string): void {
        _phase = phase;
        _step = 0;
        stepper.restart();
    }

    function _settle(phase: string): void {
        stepper.stop();
        _phase = phase;
        _step = 0;
    }

    onShownChanged: {
        if (!_ready)
            return;
        if (shown)
            Theme.crt ? _begin("warming") : _settle("settled");
        else
            Theme.crt ? _begin("fading") : _settle("gone");
    }

    Component.onCompleted: {
        _ready = true;
        if (shown && animateInitial && Theme.crt)
            _begin("warming");
    }

    Timer {
        id: stepper
        interval: Math.max(1, Theme.crtStepMs)
        repeat: true
        onTriggered: {
            root._step += 1;
            if (root._step >= root.steps)
                root._settle(root._phase === "warming" ? "settled" : "gone");
        }
    }

    Item {
        id: holder

        width: root.width
        height: root.height
        visible: root._phase !== "gone"
        enabled: root.shown
        opacity: root.ghostOpacity
        x: root.slide && root.slideFrom === "left" ? Math.round(-root.width * (1 - root.progress)) : 0
        y: root.slide && root.slideFrom === "top" ? Math.round(-root.height * (1 - root.progress)) : 0

        layer.enabled: Theme.crt && root.busy
        layer.effect: ShaderEffect {
            property var source
            property color base: Theme.bg
            property vector2d texel: Qt.vector2d(1 / Math.max(1, root.width), 1 / Math.max(1, root.height))
            property real level: root.warmLevel
            property real smear: root.smear

            fragmentShader: Qt.resolvedUrl("../generated/shaders/phosphor.frag.qsb")
        }
    }

    CrtGrid {
        anchors.fill: parent
        z: 100
        visible: root.grid && root._phase !== "gone" && Theme.crt && (Theme.crtGrid > 0 || Theme.crtGrille > 0)
    }
}
