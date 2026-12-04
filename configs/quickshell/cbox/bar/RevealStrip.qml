import QtQuick
import Quickshell
import Quickshell.Wayland
import qs

// An invisible strip along the very top of the screen: the pointer pushed against
// the top edge enters it, and the bar is revealed (BarState). It exists whenever
// the bar is not docked, behind a fullscreen window or hidden by the user; a docked
// bar needs none, it is the edge itself.
//
// It must be on the Overlay layer: Hyprland draws no Top layer above a fullscreen
// window, and sends it no pointer. It is only 2 px tall, so it takes the pointer
// of nothing but that top row of pixels; the bar it reveals is not under it, it is
// a window of its own. While the bar is revealed the strip stays, under the bar,
// so a pointer that has not moved since the reveal still counts as at the edge.
PanelWindow {
    id: root

    required property bool outputAttached

    // Bar.qml sets the screen while both layers are unmapped.
    visible: outputAttached && !BarState.docked
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: 2
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "cbox-bar-edge"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Unmapped under the pointer, the strip gets no leave event.
    onVisibleChanged: {
        if (!visible)
            BarState.pointerOnEdge(false);
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton

        onContainsMouseChanged: BarState.pointerOnEdge(root.visible && containsMouse)
    }
}
