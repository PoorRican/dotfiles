// Gateway answers -> the neutral shapes the panel reads (see agent/AgentSession.qml),
// plus the few decisions about the connection that are pure data.

// What this adapter was written against. Anything else still runs, with a notice.
export const EXPECTED = { contract: 8, version: "0.21.5" };

// Session `source` the adapter creates sessions with, so they can be told apart
// from the ones Hermes's own TUI makes.
export const SOURCE = "cbox-panel";

function str(value) {
    return typeof value === "string" ? value : "";
}

// The line of the gateway's stderr most likely to say why it died: the last one
// that looks like a failure (the TUI picks lines the same way), or "". Stderr is
// a log, never protocol; this is only for the text of an error state.
export function diagnosis(lines) {
    const failure = /Traceback|\w+Error:|CRITICAL|\[gateway-turn\]|\[gateway-exit\]|launch-gateway:/;
    for (let i = lines.length - 1; i >= 0; --i) {
        if (failure.test(lines[i]))
            return lines[i];
    }
    return "";
}

// Empty when `info` shows nothing to complain about, or has not yet said
// (the first, lazy snapshot carries the contract number but no version).
export function versionNotice(info) {
    if (info === null || typeof info !== "object" || info.version === undefined)
        return "";
    const parts = [];
    if (info.desktop_contract !== undefined && info.desktop_contract !== EXPECTED.contract)
        parts.push("front-end contract " + info.desktop_contract + " (expected " + EXPECTED.contract + ")");
    if (info.version !== EXPECTED.version)
        parts.push("Hermes " + info.version + " (expected " + EXPECTED.version + ")");
    if (parts.length === 0)
        return "";
    return "this panel was written for Hermes " + EXPECTED.version + " / contract " + EXPECTED.contract
        + "; the gateway reports " + parts.join(", ") + ". It keeps running, but some things may misbehave.";
}

// ---- sessions ---------------------------------------------------------------

function oneLine(text, limit) {
    const flat = str(text).replace(/\s+/g, " ").trim();
    return flat.length > limit ? flat.substring(0, limit - 1) + "\u2026" : flat;
}

export function sessionRows(result) {
    const list = result !== null && typeof result === "object" && Array.isArray(result.sessions) ? result.sessions : [];
    const rows = [];
    for (const s of list) {
        if (s === null || typeof s !== "object" || str(s.id) === "")
            continue;
        const preview = oneLine(s.preview, 70);
        const count = typeof s.message_count === "number" ? s.message_count : 0;
        rows.push({
            id: s.id,
            title: str(s.title) !== "" ? s.title : preview,
            detail: count + (count === 1 ? " message" : " messages") + (preview !== "" ? " \u00b7 " + preview : ""),
            updatedAt: typeof s.started_at === "number" ? s.started_at : 0
        });
    }
    return rows;
}

// The durable id of the session a resumed or created session stands for.
export function durableId(result) {
    for (const key of ["stored_session_id", "resumed", "session_key"]) {
        if (result && typeof result[key] === "string" && result[key] !== "")
            return result[key];
    }
    return "";
}

// ---- models -----------------------------------------------------------------

// Flat model list over the providers the gateway offers, then the models an
// earlier answer listed that this one no longer does: the gateway adds the
// session's own model to its list, so a model the session was switched away
// from (the profile's default, say) would otherwise vanish and could not be
// switched back to. `lookup` maps a model id of ours back to what `config.set`
// needs; `previous` is the { models, lookup } of the earlier answer.
export function modelCatalog(result, previous) {
    const models = [];
    const lookup = {};
    const add = (provider, model, providerName) => {
        const id = provider + ":" + model;
        if (lookup[id] !== undefined)
            return;
        models.push({ id: id, name: model, description: providerName !== "" ? providerName : provider });
        lookup[id] = { provider: provider, model: model };
    };
    const providers = result !== null && typeof result === "object" && Array.isArray(result.providers) ? result.providers : [];
    for (const p of providers) {
        if (p === null || typeof p !== "object" || str(p.slug) === "" || !Array.isArray(p.models))
            continue;
        for (const name of p.models) {
            if (typeof name === "string" && name !== "")
                add(p.slug, name, str(p.name));
        }
    }
    const provider = str(result && result.provider);
    const model = str(result && result.model);
    if (provider !== "" && model !== "") {
        const named = providers.find(p => p !== null && typeof p === "object" && p.slug === provider);
        add(provider, model, named ? str(named.name) : "");
    }
    if (previous && Array.isArray(previous.models)) {
        for (const m of previous.models) {
            const entry = previous.lookup[m.id];
            if (entry !== undefined && lookup[m.id] === undefined) {
                models.push(m);
                lookup[m.id] = entry;
            }
        }
    }
    const current = provider !== "" && model !== "" ? provider + ":" + model : "";
    return { models: models, lookup: lookup, current: current };
}

// The value for `config.set model`, scoped to the session.
export function modelValue(entry) {
    return entry.model + " --provider " + entry.provider + " --session";
}

// ---- completions ------------------------------------------------------------

// `text` is the composer text the answer is for; `target` comes from
// slash.completionTarget. A gateway `replace_from` counts from the start of
// `target.rpcText`, and its items carry no leading "/" for the token stage.
export function completionAnswer(text, target, result) {
    const r = result !== null && typeof result === "object" ? result : {};
    const raw = Array.isArray(r.items) ? r.items : [];
    const replace = typeof r.replace_from === "number" ? r.replace_from : 1;
    const from = target.from + replace;
    // Stage of the command token (the "/" right before the replaced span) or of its arguments.
    const tokenStage = text.charAt(from - 1) === "/";
    const items = [];
    for (const item of raw) {
        if (item === null || typeof item !== "object" || str(item.text) === "")
            continue;
        const kind = item.kind === "skill" ? "skill" : (tokenStage ? "command" : "argument");
        if (target.skillsOnly && kind !== "skill")
            continue;
        items.push({
            insert: tokenStage ? "/" + item.text.replace(/^\//, "") : item.text,
            label: str(item.display) !== "" ? item.display : item.text,
            description: str(item.meta),
            kind: kind
        });
    }
    return { query: text, replaceFrom: tokenStage ? from - 1 : from, items: items };
}

// Skills the gateway's slash catalogue lists. Their description comes behind a
// marker the gateway puts in front of it.
export function skillsFromCompletions(result) {
    const raw = result !== null && typeof result === "object" && Array.isArray(result.items) ? result.items : [];
    const skills = [];
    const seen = {};
    for (const item of raw) {
        if (item === null || typeof item !== "object" || item.kind !== "skill" || str(item.text) === "")
            continue;
        const name = item.text.replace(/^\//, "");
        if (seen[name])
            continue;
        seen[name] = true;
        skills.push({ name: name, description: str(item.meta).replace(/^[^A-Za-z0-9\s]+\s+/, "") });
    }
    skills.sort((a, b) => a.name < b.name ? -1 : a.name > b.name ? 1 : 0);
    return skills;
}

// ---- usage ------------------------------------------------------------------

// { used, size } in tokens of context, or null while the gateway has not said.
export function usageFrom(usage) {
    if (usage === null || typeof usage !== "object")
        return null;
    const size = usage.context_max;
    if (typeof size !== "number" || size <= 0)
        return null;
    const used = typeof usage.context_used === "number" ? usage.context_used : (typeof usage.prompt === "number" ? usage.prompt : 0);
    return { used: used, size: size };
}

// ---- remembered session per directory --------------------------------------

// The file holds { "<cwd>": "<durable session id>" } for one agent.
export function storedSession(text, cwd) {
    try {
        const map = JSON.parse(text);
        if (map !== null && typeof map === "object" && typeof map[cwd] === "string")
            return map[cwd];
    } catch (e) {
        // missing or damaged: nothing remembered
    }
    return "";
}

export function rememberSession(text, cwd, id) {
    let map = {};
    try {
        const parsed = JSON.parse(text);
        if (parsed !== null && typeof parsed === "object" && !Array.isArray(parsed))
            map = parsed;
    } catch (e) {
        // start a new map
    }
    map[cwd] = id;
    return JSON.stringify(map, null, 2) + "\n";
}

export function forgetSession(text, cwd) {
    let map = {};
    try {
        const parsed = JSON.parse(text);
        if (parsed !== null && typeof parsed === "object" && !Array.isArray(parsed))
            map = parsed;
    } catch (e) {
        // nothing to forget
    }
    delete map[cwd];
    return JSON.stringify(map, null, 2) + "\n";
}

// File name for an agent's map; the id comes from the config and is not trusted
// to be a safe path component.
export function storeFileName(agentId) {
    return "sessions-" + agentId.replace(/[^A-Za-z0-9._-]/g, "_") + ".json";
}
