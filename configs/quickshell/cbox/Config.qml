pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Deployment values for the shell, read from config.json in the shell root.
// Missing keys fall back to the defaults below; an unreadable file is logged
// and treated as empty. config.json is read-only and stays the default; what
// the user changes at run time lives in Settings (see `profiles`).
Singleton {
    id: root

    FileView {
        id: file
        path: Quickshell.shellPath("config.json")
        blockLoading: true
    }

    readonly property var raw: {
        try {
            const parsed = JSON.parse(file.text());
            return parsed !== null && typeof parsed === "object" ? parsed : {};
        } catch (e) {
            console.error("cbox Config: cannot parse config.json: " + e);
            return {};
        }
    }

    function str(key: string, fallback: string): string {
        return typeof raw[key] === "string" && raw[key] !== "" ? raw[key] : fallback;
    }

    // [{ id, label, cwd, approvals, adapter }]: the profiles in config.json, as
    // validated by normalizeProfiles.
    readonly property var defaultProfiles: normalizeProfiles(raw.profiles, "config.json")

    // The list was changed in the settings (Settings.agentProfiles holds it).
    readonly property bool profilesOverridden: Array.isArray(Settings.agentProfiles)

    // [{ id, label, cwd, approvals, adapter }]; one agent tab per entry, in this
    // order. The list the user chose in the settings when there is one (it
    // replaces the default as a whole, an empty list meaning no agent tabs),
    // else defaultProfiles. `approvals` is "auto" or "ask"; `adapter` names the
    // AgentSession type that serves the profile (see agent/Agents.qml).
    readonly property var profiles: profilesOverridden ? normalizeProfiles(Settings.agentProfiles, "settings") : defaultProfiles

    // `list` as profiles: entries without an id, and repeated ids, are logged
    // and skipped; missing fields get their default (label = id, cwd = home,
    // approvals auto, adapter hermes); an approvals value other than "auto" is
    // "ask", which is how the session treats it anyway.
    function normalizeProfiles(list: var, source: string): var {
        const given = Array.isArray(list) ? list : [];
        const home = Quickshell.env("HOME") || "/";
        const seen = {};
        const out = [];
        for (let i = 0; i < given.length; ++i) {
            const p = given[i];
            if (p === null || typeof p !== "object" || typeof p.id !== "string" || p.id === "") {
                console.error("cbox Config: profile #" + i + " in " + source + " has no id; skipped");
                continue;
            }
            if (seen[p.id] === true) {
                console.error("cbox Config: profile '" + p.id + "' appears twice in " + source + "; the first one counts");
                continue;
            }
            seen[p.id] = true;
            out.push({
                id: p.id,
                label: typeof p.label === "string" && p.label !== "" ? p.label : p.id,
                cwd: typeof p.cwd === "string" && p.cwd !== "" ? p.cwd : home,
                approvals: p.approvals === undefined || p.approvals === "auto" ? "auto" : "ask",
                adapter: typeof p.adapter === "string" && p.adapter !== "" ? p.adapter : "hermes"
            });
        }
        return out;
    }

    // Absolute path of the wiki the `today` tab opens.
    readonly property string wikiDir: str("wikiDir", "")

    // Obsidian vault name of that wiki.
    readonly property string vaultName: str("vaultName", "")

    // Executables, resolved through PATH when not absolute.
    readonly property string hermesBin: str("hermesBin", "hermes")
    readonly property string helixBin: str("helixBin", "hx")

    // The night light (display settings): hyprsunset, which the shell starts and
    // stops itself. Absolute, or through PATH.
    readonly property string hyprsunsetBin: str("hyprsunsetBin", "hyprsunset")

    // Drift (the bar's Drift widget): the script that prints its state as one
    // JSON object per run ({ text, class, tooltip }; what Waybar's custom/drift
    // reads) and the drift binary the clicks call. Absolute, or through PATH.
    readonly property string driftStatusBin: str("driftStatusBin", (Quickshell.env("HOME") || "") + "/.local/bin/waybar-drift")
    readonly property string driftBin: str("driftBin", (Quickshell.env("HOME") || "") + "/.local/bin/drift")
}
