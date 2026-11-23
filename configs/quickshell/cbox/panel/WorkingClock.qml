pragma Singleton

import QtQuick

// The one continuous animation of the panel: a slow phase 0..1 that every visible
// WorkingMark reads, so that marks side by side ripple together. It runs only while
// at least one mark is on screen.
QtObject {
    id: root

    property int users: 0
    property real phase: 0

    property NumberAnimation sweep: NumberAnimation {
        target: root
        property: "phase"
        from: 0
        to: 1
        duration: 2100
        loops: Animation.Infinite
        running: root.users > 0
    }
}
