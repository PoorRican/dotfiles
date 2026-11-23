pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.deco
import qs.windows

// What the overview shows, on one sheet of glass that covers the whole screen
// (square, no line: it touches every edge): the filter line, workspaces 1 to 10
// as tiles (two rows of five), a row of scratchpad tiles with a "new scratchpad"
// tile at its end, and the app rail, each under a quiet heading. Windows are drawn
// on their tiles; a click goes to one, a drag moves it to another tile.
//
// Large quiet planes and type: nothing here is ornament. The selection (the
// selected window's pair, the accent on the workspace you are on) is the only
// colour that is not edge or ink.
//
// This item also turns pointer positions into tiles (a drop) and finds the
// nearest window in a direction (the arrow keys), because only it knows where
// everything is drawn.
//
// The sheet comes in with `presence` 0 to 1: the glass fades in and the content
// rises a few pixels.
Item {
    id: root

    // The OverviewState.
    required property var st

    // How far the overview has come in; Overview animates it.
    property real presence: 1

    // How far the content rises while it comes in, px.
    readonly property int rise: 14

    // ---- layout -----------------------------------------------------------------------

    readonly property real margin: 56
    readonly property real gap: 16
    readonly property int cols: 5
    readonly property real sectionGap: 28
    readonly property real headerHeight: 48
    // A section's heading and the space under it.
    readonly property real headingHeight: 40
    readonly property real railEntryHeight: 112

    // Width over height of the monitor the tiles stand for.
    readonly property real aspect: Desktop.screen && Desktop.screen.height > 0 ? Desktop.screen.width / Desktop.screen.height : 16 / 9

    // A tile's chrome around its plate: the margin each side, and the header.
    readonly property real tilePad: 12
    readonly property real tileChrome: 2 * tilePad + 52
    readonly property real scratchChrome: 2 * tilePad + 36

    // The scratchpad tiles and the "new" tile share the row.
    readonly property int scratchCount: st.scratchpads.length + 1
    readonly property real scratchWidth: Math.floor(Math.max(180, Math.min(380, (width - 2 * margin - (scratchCount - 1) * gap) / scratchCount)))
    readonly property real scratchHeight: Math.round((scratchWidth - 2 * tilePad) / aspect + scratchChrome)

    // What is left for the grid of workspaces.
    readonly property real gridRoom: height - 2 * margin - headerHeight - 3 * headingHeight - 3 * sectionGap - railEntryHeight - scratchHeight

    readonly property real tileWidth: Math.floor(Math.max(120, Math.min((width - 2 * margin - (cols - 1) * gap) / cols, ((gridRoom - gap) / 2 - tileChrome) * aspect + 2 * tilePad)))
    readonly property real tileHeight: Math.round((tileWidth - 2 * tilePad) / aspect + tileChrome)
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

    // ---- the glass -----------------------------------------------------------------------------------

    // One sheet over the whole screen: every edge is a screen edge, so the corners
    // are square and no line runs along them; the compositor blurs the desktop
    // behind it. The glass is there well before the content has finished coming in.
    GlassSheet {
        anchors.fill: parent
        // A touch denser than a floating sheet: this one is behind a whole screen of small type.
        tint: Theme.glassScrim
        attached: "top right bottom left"
        shadow: false
        frame: "none"
        opacity: Math.min(1, root.presence / 0.4)
    }

    // A click on the background closes.
    MouseArea {
        anchors.fill: parent
        onClicked: root.st.closeRequested()
    }

    // ---- content -----------------------------------------------------------------------------------

    Column {
        id: content

        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2 + (1 - root.presence) * root.rise)
        opacity: root.presence
        spacing: root.sectionGap

        // The filter line: the title, or what has been typed, and the keys.
        Item {
            width: root.gridWidth
            height: root.headerHeight

            RoleText {
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.st.filtering && !root.st.typing
                role: "heading"
                text: "overview"
                color: Theme.accT
            }

            // What is being typed: a recessed field with the accent line (it has the keys).
            Item {
                id: field

                visible: root.st.filtering || root.st.typing
                anchors.verticalCenter: parent.verticalCenter
                width: 520
                height: 44

                CutShape {
                    anchors.fill: parent
                    cut: Theme.cutSmall
                    fillColor: Theme.ink
                    frame: "secondary"
                    lineColor: Theme.accent
                }

                RoleText {
                    id: slash

                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    role: "value"
                    text: "/"
                    color: Theme.mutedT
                }

                RoleText {
                    id: typed

                    x: slash.x + slash.width + 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, field.width - x - 32)
                    role: "value"
                    text: root.st.filter
                    color: Theme.fg
                    elide: Text.ElideLeft
                }

                // The caret.
                Rectangle {
                    x: typed.x + typed.width + 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 2
                    height: 22
                    color: Theme.accent
                }

                // Nothing typed yet (after `/`).
                RoleText {
                    x: typed.x + 16
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.st.filter === ""
                    role: "note"
                    text: "title or application"
                    color: Theme.mutedT
                }
            }

            RoleText {
                anchors.left: field.right
                anchors.leftMargin: 24
                anchors.verticalCenter: parent.verticalCenter
                visible: root.st.filtering
                role: "label"
                text: root.st.selectable.length === 0 ? "no matches" : (root.st.selectable.length === 1 ? "1 match" : root.st.selectable.length + " matches")
                color: root.st.selectable.length > 0 ? Theme.accT : Theme.urgT
            }

            RoleText {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                role: "caption"
                text: "type: filter    arrows: select    enter: go    1-9: apps    drag: move    esc: close"
                color: Theme.mutedT
            }
        }

        // Workspaces 1 to 10.
        Column {
            spacing: 0

            SectionHeading {
                width: root.gridWidth
                height: root.headingHeight
                text: "workspaces"
            }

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
        }

        // Scratchpads.
        Column {
            spacing: 0

            SectionHeading {
                width: root.gridWidth
                height: root.headingHeight
                text: "scratchpads"
            }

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
        Column {
            spacing: 0

            SectionHeading {
                width: root.gridWidth
                height: root.headingHeight
                text: "apps"
            }

            Row {
                id: railRow

                spacing: 12

                Repeater {
                    model: root.st.rail

                    delegate: RailEntry {
                        required property var modelData
                        required property int index

                        entry: modelData
                        number: index + 1
                        st: root.st
                        height: root.railEntryHeight

                        onActivated: root.st.activateRail(index)
                        onPinToggled: Apps.togglePin(modelData)
                    }
                }
            }
        }
    }

    // ---- the window being dragged ---------------------------------------------------------------------

    // It lifts off its tile and follows the pointer: a small card with the window's
    // snapshot, a shadow and the primary pair. The tile it was taken from keeps a
    // faint copy (WindowThumb dims the dragged window).
    GlassSheet {
        id: ghost

        readonly property var source: root.dragWin !== null ? root.thumbs[root.dragWin.address] : undefined
        readonly property bool still: source !== undefined && source.hasStill

        visible: root.dragWin !== null
        x: Math.round(Math.min(root.dragX + 18, root.width - width - 24))
        y: Math.round(Math.min(root.dragY + 18, root.height - height - 24))
        z: 1000
        width: 260
        height: 14 + plate.height + 10 + dragTitle.height + 14
        cut: Theme.cutSmall
        elevation: 2
        frame: "primary"
        rim: false

        Item {
            id: plate

            x: 14
            y: 14
            width: ghost.width - 28
            height: 120

            Rectangle {
                anchors.fill: parent
                color: Theme.bg
            }

            Image {
                anchors.fill: parent
                visible: ghost.still
                source: ghost.still ? ghost.source.stillSource : ""
                fillMode: Image.PreserveAspectFit
                smooth: true
                cache: false
            }

            AppIcon {
                anchors.centerIn: parent
                visible: !ghost.still
                icon: root.dragWin !== null ? root.dragWin.app.icon : ""
                name: root.dragWin !== null ? root.dragWin.app.name : ""
                size: 40
            }

            CutShape {
                anchors.fill: parent
                cut: 0
                frame: "secondary"
                lineColor: Theme.accentDim
            }
        }

        RoleText {
            id: dragTitle

            x: 14
            y: plate.y + plate.height + 10
            width: ghost.width - 28
            role: "value"
            text: root.dragWin !== null ? (root.dragWin.title !== "" ? root.dragWin.title : root.dragWin.app.name) : ""
            color: Theme.fg
            elide: Text.ElideRight
        }
    }
}
