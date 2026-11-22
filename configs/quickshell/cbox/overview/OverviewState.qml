import QtQuick
import Quickshell
import qs
import qs.windows

// What the overview is doing, apart from how it looks: the filter, the
// selected window, the app-rail highlight, the scratchpad name prompt, and the
// actions the keys, the rail and the tiles share. Overview.qml owns one.
//
// Order. "Reading order" is workspace 1 to 10 and then the scratchpads in their
// listed order, and within each tile the windows left to right (then top to
// bottom). Selecting "the first match" and Tab use it.
QtObject {
    id: root

    // The overview is up. Set by Overview.qml.
    property bool active: false

    // ---- filter ---------------------------------------------------------------------------

    property string filter: ""

    // `/` was typed: the next keys, digits included, go to the filter.
    property bool typing: false

    readonly property string needle: filter.trim().toLowerCase()
    readonly property bool filtering: needle !== ""

    // A window the filter lets through.
    function matches(w: var): bool {
        return !filtering || w.searchText.indexOf(needle) >= 0;
    }

    // ---- windows in reading order ----------------------------------------------------------

    readonly property var windows: Windows.windows
    readonly property var scratchpads: Windows.scratchpads

    readonly property var ordered: {
        const left = (a, b) => a.rel.x - b.rel.x || a.rel.y - b.rel.y;
        const out = [];
        for (let id = 1; id <= 10; ++id)
            Array.prototype.push.apply(out, windows.filter(w => !w.special && w.wsId === id).sort(left));
        for (let i = 0; i < scratchpads.length; ++i)
            Array.prototype.push.apply(out, scratchpads[i].windows.slice().sort(left));
        return out;
    }

    // The windows a key can select: all, or the ones that match the filter.
    readonly property var selectable: ordered.filter(w => matches(w))

    // ---- selection ------------------------------------------------------------------------------

    // Address of the selected window, "" for none.
    property string selected: ""

    readonly property var selectedWindow: Windows.byAddress(selected)

    function select(address: string): void {
        selected = address;
    }

    // The first window in reading order that the filter lets through.
    function firstMatch(): var {
        return selectable.length > 0 ? selectable[0] : null;
    }

    // Moves the selection `delta` windows along `selectable`, wrapping.
    function step(delta: int): void {
        const list = selectable;
        if (list.length === 0) {
            selected = "";
            return;
        }
        let i = list.findIndex(w => w.address === selected);
        i = i < 0 ? (delta > 0 ? 0 : list.length - 1) : ((i + delta) % list.length + list.length) % list.length;
        selected = list[i].address;
    }

    // Keeps the selection on something selectable: where the filter just moved it.
    function reselect(): void {
        const list = selectable;
        if (list.findIndex(w => w.address === selected) < 0)
            selected = list.length > 0 ? list[0].address : "";
    }

    // ---- rail ------------------------------------------------------------------------------------

    readonly property var rail: Apps.rail(windows)

    // The rail entry whose windows are highlighted across the tiles, and which of
    // its windows is selected.
    property string highlightKey: ""
    property int cycle: -1

    // A window is greyed out: the filter or the rail highlight rules it out.
    function dimmed(w: var): bool {
        return (filtering && !matches(w)) || (highlightKey !== "" && w.app.key !== highlightKey);
    }

    // A window of the highlighted application.
    function marked(w: var): bool {
        return highlightKey !== "" && w.app.key === highlightKey;
    }

    // Activates rail entry `i`: not running launches it; one window goes to it;
    // several are highlighted and each further activation selects the next of them.
    // Returns false when there is no such entry.
    function activateRail(i: int): bool {
        const item = rail[i];
        if (item === undefined)
            return false;
        filter = "";
        typing = false;
        const n = item.windows.length;
        if (n === 0) {
            Apps.launch(item);
            closeRequested();
            return true;
        }
        if (n === 1) {
            goTo(item.windows[0]);
            return true;
        }
        if (highlightKey === item.key) {
            cycle = (cycle + 1) % n;
        } else {
            highlightKey = item.key;
            // The window already focused is where the user is; start on the next.
            cycle = item.windows[0].activated ? 1 : 0;
        }
        selected = item.windows[cycle].address;
        return true;
    }

    // ---- typing -----------------------------------------------------------------------------------

    function type(text: string): void {
        highlightKey = "";
        filter = filter + text;
        reselectFirst();
    }

    function backspace(): void {
        if (filter === "") {
            typing = false;
            return;
        }
        filter = filter.slice(0, -1);
        reselectFirst();
    }

    function clearFilter(): void {
        filter = "";
        typing = false;
        reselect();
    }

    // A changed filter selects its first match.
    function reselectFirst(): void {
        const first = firstMatch();
        selected = first !== null ? first.address : "";
    }

    // ---- going somewhere ----------------------------------------------------------------------------

    signal closeRequested

    function goTo(w: var): void {
        Windows.goTo(w);
        closeRequested();
    }

    function goToWorkspace(id: int): void {
        Windows.switchWorkspace(id);
        closeRequested();
    }

    // Enter: the selected window, or when the selection is not something the filter
    // lets through, the first match. False when nothing matches.
    function commit(): bool {
        let target = selectedWindow;
        if (target === null || !matches(target))
            target = firstMatch();
        if (target === null)
            return false;
        goTo(target);
        return true;
    }

    function toggleScratchpad(name: string): void {
        Windows.toggleScratchpad(name);
        closeRequested();
    }

    // ---- dragging -----------------------------------------------------------------------------------

    // Address of the window being dragged, and the tile it is over ("ws:3" or "sp:magic").
    property string dragging: ""
    property string dropTarget: ""

    // Moves a window onto a tile. Returns false when it is already there.
    function drop(w: var, place: string): bool {
        if (place === "" || place === w.place)
            return false;
        if (place.startsWith("ws:"))
            Windows.moveToWorkspace(w, parseInt(place.slice(3), 10));
        else
            Windows.moveToScratchpad(w, place.slice(3));
        return true;
    }

    // ---- new scratchpad ---------------------------------------------------------------------------------

    // The name prompt of the "new scratchpad" tile is up, and the window (address)
    // that was dropped on the tile and goes into the new scratchpad.
    property bool creating: false
    property string pendingMove: ""

    function beginCreate(moveAddress: string): void {
        pendingMove = moveAddress;
        creating = true;
    }

    function cancelCreate(): void {
        creating = false;
        pendingMove = "";
    }

    // Creates the scratchpad `raw` names (and moves the dropped window into it). Returns
    // false, and keeps the prompt up, when the name is unusable.
    function finishCreate(raw: string): bool {
        const name = Windows.rememberScratchpad(raw);
        if (name === "")
            return false;
        const w = pendingMove !== "" ? Windows.byAddress(pendingMove) : null;
        creating = false;
        pendingMove = "";
        if (w !== null)
            Windows.moveToScratchpad(w, name);
        return true;
    }

    // ---- opening ------------------------------------------------------------------------------------------

    // Resets everything but the scratchpad list to a fresh overview, with the focused
    // window selected.
    function reset(): void {
        filter = "";
        typing = false;
        highlightKey = "";
        cycle = -1;
        dragging = "";
        dropTarget = "";
        creating = false;
        pendingMove = "";
        const current = Windows.active;
        selected = current !== null ? current.address : "";
        reselect();
    }
}
