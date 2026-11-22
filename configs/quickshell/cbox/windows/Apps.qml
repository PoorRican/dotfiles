pragma Singleton

import QtQuick
import Quickshell
import qs
import "util.js" as Util

// Which application a window belongs to, and the overview's app rail.
//
// A window knows its class (app id) only. The desktop entries give the name and
// icon, and Settings.overviewPins says which applications are pinned. A pin is
// a desktop id stem, not an exact id: "jetbrains-pycharm" finds
// jetbrains-pycharm-ab09f8ba-....desktop however Toolbox renames it, and a
// window belongs to a pin when its class is the stem, ends in it
// ("md.obsidian.Obsidian" for "obsidian"), or is the entry's StartupWMClass or
// id ("vivaldi-stable" has StartupWMClass=vivaldi, the window says
// vivaldi-stable).
Singleton {
    id: root

    // Bumped when the desktop entries or the pins change; identity() and rail()
    // read it, so every binding that calls them re-evaluates.
    property int revision: 0

    // Caches. Cleared in place and never reassigned: assigning a property
    // re-evaluates the bindings that read it at once, before the other cache is
    // cleared, and they would refill this one with stale answers.
    readonly property var _identities: ({})
    readonly property var _pinEntries: ({})

    function _invalidate(): void {
        for (const key of Object.keys(_identities))
            delete _identities[key];
        for (const key of Object.keys(_pinEntries))
            delete _pinEntries[key];
        revision += 1;
    }

    Connections {
        target: DesktopEntries

        function onApplicationsChanged(): void {
            root._invalidate();
        }
    }

    Connections {
        target: Settings

        function onOverviewPinsChanged(): void {
            root._invalidate();
        }
    }

    // ---- desktop entries -------------------------------------------------------

    // The DesktopEntry a pin names, or null when none is installed. An exact id
    // wins; otherwise ids that continue the stem after a "-" (the newest id when
    // several do).
    function pinEntry(pin: string): var {
        void root.revision;
        const p = String(pin || "").toLowerCase();
        if (p === "")
            return null;
        if (_pinEntries[p] !== undefined)
            return _pinEntries[p];
        const entries = DesktopEntries.applications.values;
        let found = null;
        const longer = [];
        for (let i = 0; i < entries.length; ++i) {
            const s = Util.stem(entries[i].id);
            if (s === p) {
                found = entries[i];
                break;
            }
            if (s.startsWith(p + "-"))
                longer.push(entries[i]);
        }
        if (found === null && longer.length > 0) {
            longer.sort((a, b) => Util.stem(a.id) < Util.stem(b.id) ? 1 : -1);
            found = longer[0];
        }
        if (found === null) {
            // A NoDisplay entry is not in `applications`; byId still finds it.
            const hit = DesktopEntries.byId(p);
            found = hit !== undefined ? hit : null;
        }
        _pinEntries[p] = found;
        return found;
    }

    // The entry for a window class that is not pinned: by StartupWMClass or id,
    // then by Quickshell's guess. Null for an application without an entry.
    function classEntry(raw: string, c: string): var {
        const entries = DesktopEntries.applications.values;
        for (let i = 0; i < entries.length; ++i) {
            if (String(entries[i].startupClass || "").toLowerCase() === c || Util.stem(entries[i].id) === c)
                return entries[i];
        }
        const guess = raw !== "" ? DesktopEntries.heuristicLookup(raw) : null;
        return guess !== undefined ? guess : null;
    }

    function pinMatches(pin: string, c: string): bool {
        const p = String(pin || "").toLowerCase();
        if (c === "" || p === "")
            return false;
        if (c === p || Util.lastSegment(c) === p)
            return true;
        const entry = pinEntry(p);
        if (entry === null)
            return false;
        return Util.stem(entry.id) === c || String(entry.startupClass || "").toLowerCase() === c;
    }

    // { key, pin, name, icon, entry, pinned } for a window class. `key` is the
    // same for every window of one application.
    function identity(cls: string): var {
        void root.revision;
        const raw = String(cls || "");
        const c = raw.toLowerCase();
        const cached = _identities[c];
        if (cached !== undefined)
            return cached;
        let result = null;
        const pins = Settings.overviewPins.filter(p => typeof p === "string");
        for (let i = 0; i < pins.length && result === null; ++i) {
            if (!pinMatches(pins[i], c))
                continue;
            const e = pinEntry(pins[i]);
            result = { key: "pin:" + pins[i], pin: pins[i], name: e !== null ? e.name : pins[i], icon: e !== null ? e.icon : pins[i], entry: e, pinned: true };
        }
        if (result === null) {
            const e = classEntry(raw, c);
            result = { key: c, pin: "", name: e !== null ? e.name : (raw !== "" ? raw : "?"), icon: e !== null ? e.icon : c, entry: e, pinned: false };
        }
        _identities[c] = result;
        return result;
    }

    // ---- the rail ----------------------------------------------------------------

    // The rail for `windows` (Windows.windows, most recently used first): the
    // pinned applications in pin order, running or not, then the other
    // running applications by the recency of their newest window. Each entry:
    // { key, pin, name, icon, entry, pinned, running, windows, badges }.
    // `windows` are most recently used first; `badges` are the places those
    // windows are on: [{ label, special }], workspaces by number, then scratchpads.
    function rail(windows: var): var {
        void root.revision;
        const byKey = {};
        const order = [];
        const pins = Settings.overviewPins.filter(p => typeof p === "string");
        for (let i = 0; i < pins.length; ++i) {
            const key = "pin:" + pins[i];
            if (byKey[key] !== undefined)
                continue;
            const e = pinEntry(pins[i]);
            byKey[key] = { key: key, pin: pins[i], name: e !== null ? e.name : pins[i], icon: e !== null ? e.icon : pins[i], entry: e, pinned: true, windows: [] };
            order.push(key);
        }
        for (let i = 0; i < windows.length; ++i) {
            const w = windows[i];
            const id = identity(w.appId);
            let item = byKey[id.key];
            if (item === undefined) {
                item = { key: id.key, pin: "", name: id.name, icon: id.icon, entry: id.entry, pinned: false, windows: [] };
                byKey[id.key] = item;
                order.push(id.key);
            }
            item.windows.push(w);
        }
        return order.map(key => {
            const item = byKey[key];
            item.running = item.windows.length > 0;
            item.badges = badges(item.windows);
            return item;
        });
    }

    function badges(windows: var): var {
        const seen = {};
        const workspaces = [];
        const scratch = [];
        for (let i = 0; i < windows.length; ++i) {
            const w = windows[i];
            if (seen[w.place] !== undefined)
                continue;
            seen[w.place] = true;
            if (w.special)
                scratch.push({ label: w.specialName, special: true });
            else
                workspaces.push({ label: String(w.wsId), special: false, id: w.wsId });
        }
        workspaces.sort((a, b) => a.id - b.id);
        scratch.sort((a, b) => a.label < b.label ? -1 : 1);
        return workspaces.concat(scratch);
    }

    // ---- actions -------------------------------------------------------------------

    // Starts the application of a rail entry. False when it has no desktop entry.
    function launch(item: var): bool {
        if (item.entry === null || item.entry === undefined) {
            console.warn("cbox Apps: no desktop entry for '" + item.pin + item.name + "'; cannot launch it");
            return false;
        }
        item.entry.execute();
        return true;
    }

    // Pins or unpins the application of a rail entry. The pin is the desktop id
    // stem (Toolbox's UUID suffix removed), or the window class without an entry.
    function togglePin(item: var): void {
        const pins = Settings.overviewPins.filter(p => typeof p === "string");
        if (item.pinned) {
            Settings.set("overviewPins", pins.filter(p => p !== item.pin));
            return;
        }
        const id = item.entry !== null && item.entry !== undefined ? Util.stripToolboxSuffix(Util.stem(item.entry.id)) : String(item.key);
        if (id === "" || pins.indexOf(id) >= 0)
            return;
        pins.push(id);
        Settings.set("overviewPins", pins);
    }
}
