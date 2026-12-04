pragma Singleton

import QtQuick
import Quickshell
import qs

// Which drop-down is open. One at a time: opening a drop-down closes the one
// that was open, because there is only this one `current`. While one is open the
// bar is shown (BarState.dropDownOpen), so there is a bar for it to hang from.
//
// Every DropDown registers itself here by its `name`. Open, close and toggle by
// name from QML (`DropDowns.toggle("calendar")`), from a bar item (its `dropDown`
// property does it) or from outside (`quickshell ipc -c cbox call dropdown
// toggle calendar`, see DropDownIpc.qml).
//
// A drop-down is not a window of its own: it is drawn inside the bar's window,
// which draws the bar, the crown and the open drop-down as one piece of glass
// (bar/Bar.qml, dropdown/DropHost.qml). `layer` is the item the drop-downs
// live in, and `drawn` the one that is on show: the open one, or the one that is
// still closing.
Singleton {
    id: root

    // Name of the open drop-down; "" when none is.
    property string current: ""

    // The DropDown that is drawn now: the open one, or the one still rolling up.
    // null when nothing is. The bar's glass takes its shape from it.
    property var drawn: null

    // The drop-downs' host while the bar is attached to an output.
    property Item layer: null

    Binding {
        target: BarState
        property: "dropDownOpen"
        value: root.current !== ""
    }

    // Names of the registered drop-downs, in registration order.
    property var names: []

    property var _byName: ({})

    function register(dropDown: var): void {
        if (_byName[dropDown.name] !== undefined && _byName[dropDown.name] !== dropDown)
            console.warn("cbox DropDowns: two drop-downs are named '" + dropDown.name + "'; the later one wins");
        _byName[dropDown.name] = dropDown;
        names = Object.keys(_byName);
    }

    function unregister(dropDown: var): void {
        if (_byName[dropDown.name] !== dropDown)
            return;
        delete _byName[dropDown.name];
        names = Object.keys(_byName);
        closeIf(dropDown.name);
        if (drawn === dropDown)
            drawn = null;
    }

    // Opens `name`, closing whatever else is open. False for an unknown name.
    function open(name: string): bool {
        const dropDown = _byName[name];
        if (dropDown === undefined) {
            console.warn("cbox DropDowns: no drop-down named '" + name + "' (have: " + names.join(", ") + ")");
            return false;
        }
        if (layer === null)
            return false;
        // Position first, so the glass takes its shape where it belongs.
        dropDown.place();
        current = name;
        return true;
    }

    function close(): void {
        current = "";
    }

    function closeIf(name: string): void {
        if (current === name)
            current = "";
    }

    function toggle(name: string): bool {
        if (current === name) {
            close();
            return false;
        }
        return open(name);
    }
}
