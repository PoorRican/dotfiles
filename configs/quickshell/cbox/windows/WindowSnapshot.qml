pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.deco
import qs.windows

// What a window looks like: a snapshot taken when the view opens, or, until one
// arrives and for a window the compositor will not give one of, the application
// icon (and the title).
//
// The snapshot is one captured frame (SnapshotView), not video, and it is
// shrunk at once: when the frame arrives it is rendered into a thumbnail of at
// most `maxWidth` pixels, the capture is dropped, and the full-size buffer goes
// with it. Captures wait their turn in SnapshotQueue (a few at a time, windows on
// a shown workspace and then `priority` first), so a view opens at once and its
// windows fill in; nothing waits for a capture. A compositor that has no frame
// for a window (Hyprland may have none for one on a workspace that is not shown)
// never answers: the slot is handed on after `slotMs`, and after `timeoutMs` the
// capture is dropped and the icon stays.
//
//   phase   idle      not asked to capture, or nothing to capture from
//           queued    waiting for a slot
//           capturing a slot is held and the compositor has not answered
//           grabbing  a frame arrived, the thumbnail is being rendered
//           done      the snapshot is on show
//           none      the compositor gave nothing; the icon stays
Item {
    id: root

    required property var win

    // The view is open and this snapshot may capture.
    property bool active: true

    // Lower goes first when captures wait.
    property int priority: 0

    // Widest thumbnail kept, in pixels.
    property int maxWidth: 480

    // Show the title under the icon while there is no snapshot.
    property bool showTitle: true

    // Show the three rising diamonds while a capture is on its way. A view with many
    // small snapshots turns this off, so that it does not flicker with them.
    property bool showPending: true

    readonly property bool pending: phase === "queued" || phase === "capturing" || phase === "grabbing"

    property int iconSize: 32

    property int timeoutMs: 1200

    // How long a capture keeps its slot while the compositor has not answered.
    property int slotMs: 250

    // What SnapshotQueue sorts by: the windows that are on screen go first.
    readonly property int rank: priority + (win.visibleNow ? 0 : 100)

    property string phase: "idle"
    property bool holdsSlot: false

    readonly property bool hasImage: thumb.status === Image.Ready || (loader.item !== null && loader.item.hasContent)

    // The finished still, for a view that shows the window a second time (the
    // overview's dragged window): its source while `hasStill`.
    readonly property bool hasStill: thumb.status === Image.Ready
    readonly property url stillSource: thumb.source

    clip: true

    readonly property var handle: win !== null && win.toplevel !== null ? win.toplevel.wayland : null

    function _consider(): void {
        if (phase !== "idle")
            return;
        if (!active || handle === null || handle === undefined)
            return;
        phase = "queued";
        SnapshotQueue.request(root);
    }

    onActiveChanged: {
        if (active)
            _consider();
    }
    onHandleChanged: _consider()
    Component.onCompleted: _consider()
    Component.onDestruction: SnapshotQueue.release(root)

    // Called by SnapshotQueue when this snapshot holds a slot.
    function begin(): void {
        phase = "capturing";
        loader.active = true;
        timeout.restart();
        retry.restart();
        slot.restart();
    }

    function _finish(next: string): void {
        timeout.stop();
        retry.stop();
        slot.stop();
        grabTimeout.stop();
        phase = next;
        SnapshotQueue.release(root);
    }

    function _frameArrived(view: var): void {
        if (phase !== "capturing")
            return;
        timeout.stop();
        retry.stop();
        slot.stop();
        phase = "grabbing";
        const size = view.sourceSize;
        const w = Math.max(1, Math.min(root.maxWidth, size.width > 0 ? size.width : root.maxWidth));
        const h = Math.max(1, Math.round(w * (size.height > 0 && size.width > 0 ? size.height / size.width : 0.625)));
        // The view is sized to fit this item, so the grab has this aspect ratio.
        const ok = view.grabToImage(result => {
            if (root.phase !== "grabbing")
                return;
            root._grab = result;
            thumb.source = result.url;
        }, Qt.size(w, h));
        if (ok)
            grabTimeout.restart();
        else
            _finish("done");
    }

    // The grab result is held so its image does not go away under the Image.
    property var _grab: null

    // The plate the frame sits on: the window's own colour, ink dark. The caller
    // draws the line around it.
    Rectangle {
        anchors.fill: parent
        color: Theme.bg
    }

    // While there is no frame: the application's icon, quiet, and while a capture
    // is still on its way three rising diamonds (the look's "working" mark). A window
    // the compositor gave nothing for keeps the icon alone.
    Column {
        anchors.centerIn: parent
        width: parent.width - 2 * Theme.pad
        spacing: Theme.pad
        visible: !root.hasImage

        AppIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            icon: root.win.app.icon
            name: root.win.app.name
            size: Math.min(root.iconSize, Math.max(12, root.height - 2 * Theme.pad))
            opacity: root.pending ? 0.5 : 0.85
        }

        DiamondMark {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.showPending && root.pending && root.height > root.iconSize + 4 * Theme.pad
            kind: "rising"
            size: 6
            color: Theme.mutedT
        }

        RoleText {
            visible: root.showTitle && root.height > root.iconSize + 3 * Theme.fontSize
            width: parent.width
            role: "note"
            text: root.win.title !== "" ? root.win.title : root.win.app.name
            color: Theme.fg2
            elide: Text.ElideRight
            wrapMode: Text.Wrap
            maximumLineCount: 2
            horizontalAlignment: Text.AlignHCenter
        }
    }

    // The still frame, once the thumbnail exists.
    Image {
        id: thumb

        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        smooth: true
        cache: false
        visible: status === Image.Ready

        onStatusChanged: {
            if (status === Image.Ready && root.phase === "grabbing") {
                loader.active = false;
                root._finish("done");
            }
        }
    }

    // The capture, alive only while it is being taken.
    Loader {
        id: loader

        active: false
        anchors.fill: parent

        sourceComponent: Item {
            id: holder

            readonly property alias hasContent: view.hasContent
            readonly property alias sourceSize: view.sourceSize
            readonly property alias view: view

            // The frame, fitted into this item without distortion.
            SnapshotView {
                id: view

                readonly property real ratio: sourceSize.width > 0 && sourceSize.height > 0 ? sourceSize.width / sourceSize.height : 1.6

                anchors.centerIn: parent
                width: Math.min(holder.width, holder.height * ratio)
                height: width / ratio
                captureSource: root.handle
                visible: hasContent

                onHasContentChanged: {
                    if (hasContent)
                        root._frameArrived(view);
                }

                onStopped: {
                    if (root.phase === "capturing")
                        root._finish("none");
                }
            }
        }

        onLoaded: {
            // A frame is asked for when the source is set; ask once more in case
            // the compositor was not ready (retry repeats while nothing came).
            item.view.captureFrame();
        }
    }

    // Nothing arrived in time: the icon stays.
    Timer {
        id: timeout

        interval: root.timeoutMs
        onTriggered: {
            if (root.phase !== "capturing")
                return;
            loader.active = false;
            root._finish("none");
        }
    }

    // The compositor has not answered: let the next window try, and keep waiting.
    Timer {
        id: slot

        interval: root.slotMs
        onTriggered: SnapshotQueue.release(root)
    }

    // captureFrame() is cheap; repeat it while no frame has come.
    Timer {
        id: retry

        interval: 150
        repeat: true
        onTriggered: {
            if (root.phase === "capturing" && loader.item !== null)
                loader.item.view.captureFrame();
        }
    }

    // The grab never answered: keep the full frame on show.
    Timer {
        id: grabTimeout

        interval: 800
        onTriggered: {
            if (root.phase === "grabbing")
                root._finish("done");
        }
    }
}
