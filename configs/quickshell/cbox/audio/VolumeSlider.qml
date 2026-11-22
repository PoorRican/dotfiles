import QtQuick
import qs

// A volume as a row of cells (5 % each) that a click or a drag sets and the wheel
// nudges. It does not change `value` itself: the owner answers `moved` (with
// Audio.setOutputVolume, or the stream's setVolume) and the slider follows `value`.
Item {
    id: root

    // 0..1 (above 1 shows full).
    property real value: 0
    // false: drawn dim (muted).
    property bool live: true
    property int cells: 20

    signal moved(real value)

    implicitWidth: bar.implicitWidth
    implicitHeight: bar.implicitHeight

    function setCells(n: int): void {
        moved(Math.max(0, Math.min(cells, n)) / cells);
    }

    CellBar {
        id: bar

        cells: root.cells
        value: root.value
        live: root.live
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor

        function pick(x: real): void {
            // The nearest cell edge, so the left half of the first cell is 0 %.
            root.setCells(Math.round(Math.max(0, Math.min(width, x)) / width * root.cells));
        }

        onPressed: event => pick(event.x)
        onPositionChanged: event => {
            if (pressed)
                pick(event.x);
        }
        onWheel: event => root.setCells(Math.round(root.value * root.cells) + (event.angleDelta.y > 0 ? 1 : -1))
    }
}
