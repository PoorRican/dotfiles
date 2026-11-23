pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "geometry.mjs" as Geo
import qs

// A slider with the diamond thumb: a 1 px track, an accent bar up to the thumb and,
// optionally, tick marks at 0, 25, 50, 75 and 100%. It does not move itself: it
// follows `value` and answers a press or drag with `moved(value)` (clamped to
// from..to and snapped to `stepSize`), which the owner writes back.
//
//   Slider { width: 330; value: 0.34; onMoved: v => Settings.set("x", v) }
//
// The thumb is 22 px wide and overhangs the track by 11 px at each end, so the item
// is 22 px wider than the track it draws. `live: false` draws it in accentDim (the
// setting has no effect now; it can still be moved).
Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 1
    // 0: continuous.
    property real stepSize: 0
    property bool ticks: true
    property bool live: true

    signal moved(real value)

    readonly property bool pressed: mouse.pressed
    readonly property real fraction: root.to > root.from ? Math.max(0, Math.min(1, (root.value - root.from) / (root.to - root.from))) : 0
    readonly property color tone: !root.enabled ? Theme.edge : (root.live ? Theme.accent : Theme.accentDim)

    // The track runs between the thumb's extreme centres.
    readonly property real trackX: 11
    readonly property real trackWidth: Math.max(1, root.width - 22)
    readonly property real thumbX: root.trackX + root.fraction * root.trackWidth

    implicitWidth: 330
    implicitHeight: 30

    function valueAt(x: real): real {
        const f = Math.max(0, Math.min(1, (x - root.trackX) / root.trackWidth));
        let v = root.from + f * (root.to - root.from);
        if (root.stepSize > 0)
            v = root.from + Math.round((v - root.from) / root.stepSize) * root.stepSize;
        return Math.max(root.from, Math.min(root.to, v));
    }

    // Track and filled part: axis-aligned, so plain rectangles on whole pixels.
    Rectangle {
        x: root.trackX
        y: 14
        width: root.trackWidth
        height: 1
        color: Theme.edge
    }

    Rectangle {
        x: root.trackX
        y: 12
        width: Math.round(root.thumbX - root.trackX)
        height: 4
        color: root.tone
    }

    Repeater {
        model: root.ticks ? 5 : 0

        delegate: Rectangle {
            required property int index

            x: Math.round(root.trackX + root.trackWidth * index / 4)
            y: 24
            width: 1
            height: index % 2 === 0 ? 5 : 3
            color: Theme.muted
        }
    }

    // The thumb: a 1.6 px diamond outline around a recessed centre, and a small diamond.
    Shape {
        x: Math.round(root.thumbX) - 13
        y: 1
        width: 26
        height: 26
        preferredRendererType: Shape.CurveRenderer

        Band {
            polygons: [Geo.diamond(13, 13.5, 12.6)]
            color: root.tone
        }

        Band {
            polygons: [Geo.diamond(13, 13.5, 12.6 - 1.6 * Math.SQRT2)]
            color: Theme.ink
        }

        Band {
            polygons: [Geo.diamond(13, 13.5, 5)]
            color: root.tone
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onPressed: event => root.moved(root.valueAt(event.x))
        onPositionChanged: event => {
            if (pressed)
                root.moved(root.valueAt(event.x));
        }
    }
}
