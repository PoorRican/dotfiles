// Slash commands the way Hermes's own client handles them, as pure decisions.
//
// The adapter asks `parseSlash`/`looksLikeSlash` what a composer text is, runs
// `slash.exec` (the gateway executes the command), falls back to
// `command.dispatch` when the gateway says the command is not its to execute,
// and turns whatever comes back into the actions `planDirective` lists. Nothing
// here talks to the gateway.

const SLASH_COMMAND = /^\/[^\s/]*(?:\s|$)/;
const INLINE_SLASH = /\s\/([a-zA-Z][\w-]*)?$/;
// Gateway code for "this is not a command the slash worker runs".
const NOT_DISPATCHABLE = 4018;
const NOT_MINE = /^skill command: use command\.dispatch for \/|use command\.dispatch for \/snapshot restore/;

// "/name rest": a command. "/usr/bin/ls" or "/" followed by a path is plain text.
export function looksLikeSlash(text) {
    return SLASH_COMMAND.test(text);
}

export function parseSlash(text) {
    const m = /^(\S+)([\s\S]*)$/.exec(String(text).replace(/^\/+/, ""));
    return m ? { name: m[1].toLowerCase(), arg: m[2].trim() } : { name: "", arg: "" };
}

// `/model x` switches the model; a typed `--global` must not make it persistent.
export function sessionModelArg(arg) {
    const parts = String(arg).trim().split(/\s+/).filter(p => p !== "" && p !== "--tui-session" && p !== "--global" && p !== "--session");
    return parts.length > 0 ? parts.join(" ") + " --session" : "";
}

// What the gateway answers with when a slash command is a directive for the
// client rather than output: alias, exec, plugin, prefill, send, skill.
export function parseDirective(raw) {
    if (raw === null || typeof raw !== "object" || Array.isArray(raw))
        return null;
    const text = value => typeof value === "string" ? value : undefined;
    switch (raw.type) {
    case "alias":
        return typeof raw.target === "string" ? { type: "alias", target: raw.target } : null;
    case "exec":
    case "plugin":
        return { type: raw.type, output: text(raw.output) };
    case "prefill":
        return typeof raw.message === "string" ? { type: "prefill", message: raw.message, notice: text(raw.notice) } : null;
    case "send":
        return typeof raw.message === "string" ? { type: "send", message: raw.message, notice: text(raw.notice), display: text(raw.display) } : null;
    case "skill":
        return typeof raw.name === "string" ? { type: "skill", name: raw.name, message: text(raw.message), display: text(raw.display) } : null;
    default:
        return null;
    }
}

// A failed `slash.exec` falls back to `command.dispatch` when the gateway says
// the command is for dispatch (a skill or bundle; the same rule Hermes's own
// client applies), and when it failed with no gateway code at all, unless the
// text says the slash worker or the connection is the problem.
export function shouldFallbackToDispatch(error) {
    if (!error)
        return false;
    if (error.code === NOT_DISPATCHABLE)
        return NOT_MINE.test(error.message || "");
    if (error.code !== undefined && error.code !== -1)
        return false;
    return !/slash worker|timed out|not connected|not running|exited/.test(error.message || "");
}

// Actions for one directive; `name` is the typed command, `arg` its argument
// text, `typed` the whole typed text (what a skill row shows when the gateway
// supplies no short form).
//   show     { text }                 a notice row with output
//   submit   { message, shown }       send `message` as a prompt, show `shown` as the user row
//   alias    { text }                 run this slash text instead
//   prefill  { text }                 offer text for the composer
export function planDirective(directive, name, arg, typed) {
    const actions = [];
    const shownOf = display => display !== undefined && display.trim() !== "" ? display.trim() : typed;
    switch (directive.type) {
    case "exec":
    case "plugin":
        actions.push({ type: "show", text: directive.output || "(no output)" });
        break;
    case "alias":
        actions.push({ type: "alias", text: "/" + directive.target + (arg !== "" ? " " + arg : "") });
        break;
    case "skill":
        if (directive.message !== undefined && directive.message.trim() !== "")
            actions.push({ type: "submit", message: directive.message, shown: shownOf(directive.display) });
        else
            actions.push({ type: "show", text: "/" + name + ": skill payload missing message" });
        break;
    case "send":
        if (directive.notice !== undefined && directive.notice.trim() !== "")
            actions.push({ type: "show", text: directive.notice });
        if (directive.message.trim() !== "")
            actions.push({ type: "submit", message: directive.message, shown: shownOf(directive.display) });
        else
            actions.push({ type: "show", text: "/" + name + ": empty message" });
        break;
    case "prefill":
        if (directive.notice !== undefined && directive.notice.trim() !== "")
            actions.push({ type: "show", text: directive.notice });
        if (directive.message !== "")
            actions.push({ type: "prefill", text: directive.message });
        break;
    }
    return actions;
}

// Output of a command the gateway ran itself.
export function outputText(result) {
    const body = result && typeof result.output === "string" && result.output !== "" ? result.output : null;
    const warning = result && typeof result.warning === "string" && result.warning !== "" ? result.warning : "";
    return (warning !== "" ? "warning: " + warning + "\n" : "") + (body === null ? "(no output)" : body);
}

// What to ask the gateway for while the user types: null when no completion
// applies. `rpcText` is the text for `complete.slash`; `from` the index in the
// composer text that a gateway `replace_from` counts from; `skillsOnly` marks a
// `/token` typed in the middle of a message, where only skills make sense.
export function completionTarget(text) {
    if (looksLikeSlash(text)) {
        if (/^\/model(?:\s|$)/.test(text))
            return null;
        return { rpcText: text, from: 0, skillsOnly: false };
    }
    const m = INLINE_SLASH.exec(text);
    if (!m)
        return null;
    const query = m[1] || "";
    return { rpcText: "/" + query, from: text.length - query.length - 1, skillsOnly: true };
}
