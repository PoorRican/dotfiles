import QtQuick
import qs

// A plain hairline between two groups of a drop-down section (the device list and the
// volume line under it): `Theme.edge`, 12 px in from the column's sides, 23 px of air
// above it and 15 below.
Item {
    width: parent ? parent.width : 0
    height: 39

    Rectangle {
        x: 12
        y: 23
        width: parent.width - 24
        height: 1
        color: Theme.edge
    }
}
