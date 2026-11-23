pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.panel
import qs.windows

// What the overview shows, top to bottom: the filter line, workspaces 1 to 10
// as tiles (two rows of five), a row of scratchpad tiles with a "new
// scratchpad" tile at its end, and the app rail. Windows are drawn on their
// tiles; a click goes to one, a drag moves it to another tile.
//
// This item also turns pointer positions into tiles (a drop) and finds the
// nearest window in a direction (the arrow keys), because only it knows where
// everything is drawn.
Item {
    id: root

    // The OverviewState.
    required property var st

    // ---- layout -----------------------------------------------------------------------

    readonly property real margin: 48
    readonly property real gap: 16
    readonly property int cols: 5
    readonly property real sectionGap: 22
    readonly property real headerHeight: Theme.fontSize + 2 * Theme.pad
    readonly property real labelHeight: Theme.fontSize + Theme.pad
    readonly property real railHeight: 104

    // Width over height of the monitor the tiles stand for.
    readonly property real aspect: Desktop.screen && Desktop.screen.height > 0 ? Desktop.screen.width / Desktop.screen.height : 16 / 9

    // The scratchpad tiles and the "new" tile share the row.
    readonly property int scratchCount: st.scratchpads.length + 1
    readonly property real scratchWidth: Math.max(140, Math.min(380, (width - 2 * margin - (scratchCount - 1) * gap) / scratchCount))
    readonly property real scratchHeight: scratchWidth / aspect + labelHeight

    // What is left for the grid of workspaces.
    readonly property real gridRoom: height - 2 * margin - headerHeight - railHeight - labelHeight - scratchHeight - 3 * sectionGap

    readonly property real tileWidth: Math.max(120, Math.min((width - 2 * margin - (cols - 1) * gap) / cols, ((gridRoom - gap) / 2 - labelHeight) * aspect))
    readonly property real tileHeight: tileWidth / aspect + labelHeight
    readonly property real gridWidth: cols * tileWidth + (cols - 1) * gap

    // ---- where things are drawn ----------------------------------------------------------

    property var tiles: []
    property var thumbs: ({})

    function addTile(tile: var): void {
        tiles = tiles.concat([tile]);
    }

    function removeTile(tile: var): void {
        tiles = tiles.filter(t => t !== tile);
    }

    function addThumb(address: string, item: var): void {
        thumbs[address] = item;
    }

    function removeThumb(address: string, item: var): void {
        if (thumbs[address] === item)
            delete thumbs[address];
    }

    // Where everything is drawn, in window coordinates, as JSON for `overview layout`: every tile by
    // place, every window thumbnail by address, every rail entry by key, each as [x, y, w, h].
    function describe(): string {
        const rect = item => {
            const p = item.mapToItem(null, 0, 0);
            return [Math.round(p.x), Math.round(p.y), Math.round(item.width), Math.round(item.height)];
        };
        const out = { tiles: {}, thumbs: {}, rail: {} };
        for (let i = 0; i < tiles.length; ++i)
            out.tiles[tiles[i].place] = rect(tiles[i]);
        for (const address of Object.keys(thumbs))
            out.thumbs[address] = rect(thumbs[address]);
        for (let i = 0; i < railRow.children.length; ++i) {
            const child = railRow.children[i];
            if (child.entry !== undefined)
                out.rail[child.entry.key] = rect(child);
        }
        return JSON.stringify(out);
    }

    // The tile under a point given in window coordinates, or null.
    function tileAt(sx: real, sy: real): var {
        const p = root.mapFromItem(null, sx, sy);
        for (let i = 0; i < tiles.length; ++i) {
            const q = tiles[i].mapFromItem(root, p.x, p.y);
            if (q.x >= 0 && q.y >= 0 && q.x < tiles[i].width && q.y < tiles[i].height)
                return tiles[i];
        }
        return null;
    }

    function _center(item: var): var {
        return item.mapToItem(root, item.width / 2, item.height / 2);
    }

    // Selects the nearest selectable window in direction (dx, dy), each -1, 0 or 1.
    // Distance along the direction counts once, distance across it twice.
    function moveSelection(dx: int, dy: int): void {
        const candidates = st.selectable;
        if (candidates.length === 0)
            return;
        const current = thumbs[st.selected];
        if (current === undefined) {
            st.step(dx > 0 || dy > 0 ? 1 : -1);
            return;
        }
        const from = _center(current);
        let best = "";
        let bestScore = Infinity;
        for (let i = 0; i < candidates.length; ++i) {
            const w = candidates[i];
            const item = thumbs[w.address];
            if (w.address === st.selected || item === undefined)
                continue;
            const to = _center(item);
            const ahead = (to.x - from.x) * dx + (to.y - from.y) * dy;
            if (ahead < 1)
                continue;
            const across = Math.abs((to.x - from.x) * dy) + Math.abs((to.y - from.y) * dx);
            if (ahead + 2 * across < bestScore) {
                bestScore = ahead + 2 * across;
                best = w.address;
            }
        }
        if (best !== "")
            st.select(best);
    }

    // ---- dragging ------------------------------------------------------------------------------

    property real dragX: 0
    property real dragY: 0
    property var dragWin: null

    function dragMoved(win: var, sx: real, sy: real): void {
        const p = root.mapFromItem(null, sx, sy);
        dragX = p.x;
        dragY = p.y;
        dragWin = win;
        st.dragging = win.address;
        const tile = tileAt(sx, sy);
        st.dropTarget = tile !== null ? tile.place : "";
    }

    function dragDropped(win: var, sx: real, sy: real): void {
        const tile = tileAt(sx, sy);
        st.dragging = "";
        st.dropTarget = "";
        dragWin = null;
        if (tile === null)
            return;
        if (tile.place === "new")
            st.beginCreate(win.address);
        else
            st.drop(win, tile.place);
    }

    // ---- content -----------------------------------------------------------------------------------

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        opacity: 0.94
    }

    // A click on the background closes.
    MouseArea {
        anchors.fill: parent
        onClicked: root.st.closeRequested()
    }

    Column {
        anchors.centerIn: parent
        spacing: root.sectionGap

        // The filter line.
        Item {
            width: root.gridWidth
            height: root.headerHeight

            PixelText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.st.filtering || root.st.typing ? "/ " + root.st.filter + "\u2588" : "OVERVIEW"
                color: Theme.accent
            }

            PixelText {
                anchors.verticalCenter: parent.verticalCenter
                x: 220
                visible: root.st.filtering
                text: root.st.selectable.length === 1 ? "1 match" : root.st.selectable.length + " matches"
                color: root.st.selectable.length > 0 ? Theme.muted : Theme.urgent
            }

            PixelText {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "type: filter   arrows: select   Enter: go   1-9: apps   drag: move   Esc: close"
                color: Theme.muted
            }
        }

        // Workspaces 1 to 10.
        Grid {
            columns: root.cols
            columnSpacing: root.gap
            rowSpacing: root.gap

            Repeater {
                model: 10

                delegate: WorkspaceTile {
                    id: tile

                    required property int index

                    readonly property int id: index + 1

                    st: root.st
                    place: "ws:" + id
                    label: String(id % 10)
                    windows: root.st.windows.filter(w => !w.special && w.wsId === id)
                    current: Windows.currentWorkspace === id
                    priorityBase: index * 20
                    width: root.tileWidth
                    height: root.tileHeight

                    onActivated: root.st.goToWorkspace(id)
                    onWindowClicked: win => root.st.goTo(win)
                    onWindowDragged: (win, sx, sy) => root.dragMoved(win, sx, sy)
                    onWindowDropped: (win, sx, sy) => root.dragDropped(win, sx, sy)
                    onThumbCreated: (address, item) => root.addThumb(address, item)
                    onThumbDestroyed: (address, item) => root.removeThumb(address, item)

                    Component.onCompleted: root.addTile(tile)
                    Component.onDestruction: root.removeTile(tile)
                }
            }
        }

        // Scratchpads.
        Column {
            spacing: 0

            Row {
                spacing: root.gap

                Repeater {
                    model: root.st.scratchpads

                    delegate: WorkspaceTile {
                        id: scratch

                        required property var modelData
                        required property int index

                        st: root.st
                        place: "sp:" + modelData.name
                        label: modelData.name
                        kind: "scratchpad"
                        windows: modelData.windows
                        priorityBase: 200 + index * 20
                        width: root.scratchWidth
                        height: root.scratchHeight

                        onActivated: root.st.toggleScratchpad(modelData.name)
                        onWindowClicked: win => root.st.goTo(win)
                        onWindowDragged: (win, sx, sy) => root.dragMoved(win, sx, sy)
                        onWindowDropped: (win, sx, sy) => root.dragDropped(win, sx, sy)
                        onForgotten: Windows.forgetScratchpad(modelData.name)
                        onThumbCreated: (address, item) => root.addThumb(address, item)
                        onThumbDestroyed: (address, item) => root.removeThumb(address, item)

                        Component.onCompleted: root.addTile(scratch)
                        Component.onDestruction: root.removeTile(scratch)
                    }
                }

                NewScratchpadTile {
                    id: fresh

                    st: root.st
                    width: root.scratchWidth
                    height: root.scratchHeight

                    Component.onCompleted: root.addTile(fresh)
                    Component.onDestruction: root.removeTile(fresh)
                }
            }
        }

        // The app rail.
        Item {
            width: root.gridWidth
            height: root.railHeight + root.labelHeight

            PixelText {
                text: "APPS"
                color: Theme.accentDim
                height: root.labelHeight
                verticalAlignment: Text.AlignVCenter
            }

            Row {
                id: railRow

                y: root.labelHeight
                spacing: Theme.pad

                Repeater {
                    model: root.st.rail

                    delegate: RailEntry {
                        required property var modelData
                        required property int index

                        entry: modelData
                        number: index + 1
                        st: root.st
                        height: root.railHeight

                        onActivated: root.st.activateRail(index)
                        onPinToggled: Apps.togglePin(modelData)
                    }
                }
            }
        }
    }

    // The window being dragged follows the pointer.
    Rectangle {
        visible: root.dragWin !== null
        x: root.dragX + 12
        y: root.dragY + 12
        z: 1000
        width: Math.min(280, ghost.implicitWidth + 3 * Theme.pad + 24)
        height: 28
        color: Theme.bgAlt
        border.width: Theme.border
        border.color: Theme.accent

        AppIcon {
            id: ghostIcon

            x: Theme.pad / 2
            anchors.verticalCenter: parent.verticalCenter
            icon: root.dragWin !== null ? root.dragWin.app.icon : ""
            name: root.dragWin !== null ? root.dragWin.app.name : ""
            size: 20
        }

        PixelText {
            id: ghost

            anchors.left: ghostIcon.right
            anchors.leftMargin: Theme.pad / 2
            anchors.right: parent.right
            anchors.rightMargin: Theme.pad / 2
            anchors.verticalCenter: parent.verticalCenter
            text: root.dragWin !== null ? (root.dragWin.title !== "" ? root.dragWin.title : root.dragWin.app.name) : ""
            elide: Text.ElideRight
        }
    }
}
