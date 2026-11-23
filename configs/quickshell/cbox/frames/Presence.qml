import QtQuick
import qs

// Shows and hides one item of a frame (a corner's shapes, the plate): it fades in with the eased `Theme.durBase`, and fades out
// the same way when the thing it draws goes (`active` turns false: the selection moved on), but it is gone before the next frame
// is drawn once the window is `held` (the tracker has found it moving): the compositor animates a window into its place, and a
// decoration that stays behind or runs ahead of it looks broken. How soon `held` is set is the tracker's business (FrameTracker).
//
// This is imperative on purpose. A Behavior whose duration depends on `held` would read the old duration (the target and the
// duration are bindings on the same change, and the animation starts before the duration has been updated), and a handler of a
// derived `want` would read `held` before it has been updated. Each input has its own handler that reads the inputs as they are.
Item {
    id: root

    required property Item target
    // The window is moving.
    required property bool held
    // The item belongs on the screen when the window is at rest.
    required property bool active

    // Nothing to draw, nothing to composite.
    visible: false
    width: 0
    height: 0

    NumberAnimation {
        id: fade

        target: root.target
        property: "opacity"
        duration: Theme.durBase
        easing.type: Theme.easeOut
    }

    function sync(): void {
        fade.stop();
        if (root.held) {
            root.target.opacity = 0;
            return;
        }
        fade.to = root.active ? 1 : 0;
        fade.start();
    }

    onHeldChanged: sync()
    onActiveChanged: sync()

    Component.onCompleted: root.target.opacity = !root.held && root.active ? 1 : 0
}
