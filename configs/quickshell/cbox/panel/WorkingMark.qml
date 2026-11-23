pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import qs
import qs.deco

// The working mark: three diamonds, the bar's "working" chip drawn once, that brighten
// in turn from left to right and fall back, a slow ripple on WorkingClock. It is the
// only thing in the panel that moves continuously; it moves only while it is on screen
// (visible, in a window that is mapped) and `running`.
//
//   WorkingMark { size: 8 }
Item {
    id: root

    property bool running: true
    property real size: 8
    property color color: Theme.accent

    // An item stays `visible` while its window is unmapped, so the window is asked too.
    readonly property bool mapped: root.Window.window !== null && root.Window.window.visible
    readonly property bool live: root.running && root.visible && root.mapped

    implicitWidth: root.size * 25 / 8
    implicitHeight: root.size

    onLiveChanged: WorkingClock.users += root.live ? 1 : -1
    Component.onCompleted: {
        if (root.live)
            WorkingClock.users += 1;
    }
    Component.onDestruction: {
        if (root.live)
            WorkingClock.users -= 1;
    }

    // Brightness 0..1 of diamond `i` for the clock's phase: a wave that crosses the three
    // diamonds once per cycle and rests a little between.
    function level(i: int): real {
        const at = WorkingClock.phase * 4 - 0.5;
        const d = Math.abs(at - i);
        const b = Math.max(0, 1 - d / 1.2);
        return b * b * (3 - 2 * b);
    }

    Repeater {
        model: 3

        delegate: DiamondMark {
            required property int index

            kind: "solid"
            size: root.size
            x: index * root.size * 8.5 / 8
            color: root.color
            opacity: root.live ? 0.28 + 0.72 * root.level(index) : 0.28 + 0.36 * index
        }
    }
}
