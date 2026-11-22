// Gateway events -> transcript rows.
//
// `Transcript` keeps a mirror of the rows the panel shows and turns each
// session event into
//   ops      what to do to the row list: { op: "add", row } | { op: "insert", index, row } |
//            { op: "set", index, patch } | { op: "remove", index } | { op: "reset", rows }
//   effects  what the adapter has to do besides: turnStarted, turnFinished,
//            usage, info, title, requestCancelled, approvalCancelled, reclaimed
// Rows are { kind, text, title, status }; kind is user | agent | thought | tool |
// notice, and a tool row's status is in_progress | completed | failed.
//
// Which events carry what is Hermes-specific and lives here only; the adapter
// and the GUI never see an event name.

const ANSI = /\u001b\[[0-9;?]*[ -/]*[@-~]/g;

export function stripAnsi(text) {
    return String(text).replace(ANSI, "");
}

function clip(text, limit) {
    return text.length > limit ? text.substring(0, limit) + "\n..." : text;
}

function str(value) {
    return typeof value === "string" ? value : "";
}

export function toolTitle(name, context) {
    const n = str(name) || "tool";
    const c = str(context).trim();
    return c === "" ? n : n + ": " + c.replace(/\s+/g, " ");
}

// Body of a tool row: the call's arguments, the diff of an edit, then the result.
export function toolBody(parts) {
    const out = [];
    if (parts.args !== null && typeof parts.args === "object" && Object.keys(parts.args).length > 0)
        out.push(clip(JSON.stringify(parts.args, null, 2), 1500));
    const diff = parts.diff ? stripAnsi(parts.diff).trim() : "";
    if (diff !== "")
        out.push(clip(diff, 4000));
    const result = stripAnsi(parts.resultText || parts.summary || "").trim();
    if (result !== "")
        out.push(clip(result, 2000));
    return out.join("\n\n");
}

// A finished tool call carries no failure flag; its parsed result says it when
// the tool reported one.
export function toolFailed(result) {
    if (result === null || typeof result !== "object" || Array.isArray(result))
        return false;
    return (typeof result.error === "string" && result.error !== "") || result.success === false;
}

export function failureText(payload) {
    const surface = payload.error_surface !== null && typeof payload.error_surface === "object" ? payload.error_surface : {};
    let head = "The turn failed";
    if (str(surface.provider) !== "")
        head += " (" + surface.provider + ")";
    if (str(surface.code) !== "")
        head += ": " + surface.code.replace(/_/g, " ");
    const raw = str(payload.error).replace(/^Error:\s*/, "").trim();
    return raw === "" ? head : head + "\n" + raw;
}

function isBareError(text, error) {
    const t = text.trim();
    const e = str(error).trim();
    return t === "" || t === "Error: " + e || t === e;
}

// Rows for the history a resumed or loaded session returns. The gateway already
// projects it for display: skill invocations appear in their short form and
// model-facing scaffolding is dropped.
export function historyRows(messages) {
    const rows = [];
    for (const m of Array.isArray(messages) ? messages : []) {
        if (m === null || typeof m !== "object")
            continue;
        const text = str(m.text);
        if (m.role === "user") {
            if (text.trim() !== "")
                rows.push({ kind: "user", text: text, title: "", status: "" });
        } else if (m.role === "assistant") {
            if (str(m.reasoning).trim() !== "")
                rows.push({ kind: "thought", text: m.reasoning.trim(), title: "", status: "" });
            if (text.trim() !== "")
                rows.push({ kind: "agent", text: text, title: "", status: "" });
        } else if (m.role === "tool") {
            rows.push({
                kind: "tool",
                text: toolBody({ args: m.args, resultText: typeof m.content === "string" ? m.content : "" }),
                title: toolTitle(m.name, m.context),
                status: "completed"
            });
        } else if (m.role === "system") {
            if (text.trim() !== "")
                rows.push({ kind: "notice", text: text, title: "", status: "" });
        }
    }
    return rows;
}

export class Transcript {
    constructor() {
        this.rows = [];
        this.turnActive = false;
        this.lastNotice = "";
        this.resetTurn();
    }

    resetTurn() {
        this.agentRow = -1;
        this.thoughtRow = -1;
        this.tools = new Map();
        this.sawReasoning = false;
        this.turnFirstRow = this.rows.length;
    }

    // The adapter calls this when it submits a prompt, so that events of the
    // turn find it open; the gateway's own turn-start event does the same.
    beginTurn() {
        this.turnActive = true;
        this.resetTurn();
    }

    reset(rows) {
        this.rows = rows.slice();
        this.lastNotice = "";
        this.turnActive = false;
        this.resetTurn();
        return [{ op: "reset", rows: this.rows.slice() }];
    }

    addRow(row, ops) {
        this.rows.push(row);
        ops.push({ op: "add", row: row });
        return this.rows.length - 1;
    }

    // Rows from `index` on move down by one: so do the indices kept for them.
    insertRow(index, row, ops) {
        this.rows.splice(index, 0, row);
        ops.push({ op: "insert", index: index, row: row });
        if (this.agentRow >= index)
            this.agentRow++;
        if (this.thoughtRow >= index)
            this.thoughtRow++;
        this.tools.forEach((at, id) => {
            if (at >= index)
                this.tools.set(id, at + 1);
        });
    }

    setRow(index, patch, ops) {
        Object.assign(this.rows[index], patch);
        ops.push({ op: "set", index: index, patch: patch });
    }

    // A row some other part of the adapter wants shown (the approvals policy's
    // note, say): it goes through here so the mirror keeps matching the list.
    append(row) {
        const ops = [];
        this.addRow({ kind: row.kind, text: row.text, title: row.title, status: row.status }, ops);
        return ops;
    }

    // Takes back the user row a rejected prompt added at `index`, if it is still
    // there and nothing was shown after it that depends on its position.
    retractUser(index, text) {
        const ops = [];
        const row = this.rows[index];
        if (row === undefined || row.kind !== "user" || row.text !== text)
            return ops;
        this.rows.splice(index, 1);
        ops.push({ op: "remove", index: index });
        const down = at => at > index ? at - 1 : at;
        this.agentRow = down(this.agentRow);
        this.thoughtRow = down(this.thoughtRow);
        this.turnFirstRow = down(this.turnFirstRow);
        this.tools.forEach((at, id) => this.tools.set(id, down(at)));
        return ops;
    }

    user(text) {
        const ops = [];
        this.addRow({ kind: "user", text: text, title: "", status: "" }, ops);
        return ops;
    }

    notice(text, title) {
        const ops = [];
        this.addNotice(text, title || "", ops);
        return ops;
    }

    addNotice(text, title, ops) {
        this.addRow({ kind: "notice", text: text, title: title, status: "" }, ops);
        this.lastNotice = text;
    }

    appendAgent(text, ops) {
        const last = this.rows.length - 1;
        if (this.agentRow >= 0 && this.agentRow === last) {
            this.setRow(last, { text: this.rows[last].text + text }, ops);
        } else {
            this.agentRow = this.addRow({ kind: "agent", text: text.replace(/^\s+/, ""), title: "", status: "" }, ops);
            this.thoughtRow = -1;
        }
    }

    appendThought(text, ops) {
        const last = this.rows.length - 1;
        if (this.thoughtRow >= 0 && this.thoughtRow === last) {
            this.setRow(last, { text: this.rows[last].text + text }, ops);
        } else {
            this.thoughtRow = this.addRow({ kind: "thought", text: text.replace(/^\s+/, ""), title: "", status: "" }, ops);
            this.agentRow = -1;
        }
    }

    // What the turn has shown as agent text so far.
    shownText() {
        let shown = "";
        for (let i = this.turnFirstRow; i < this.rows.length; ++i) {
            if (this.rows[i].kind === "agent")
                shown += this.rows[i].text;
        }
        return shown;
    }

    // The turn's final text is authoritative: add what the stream did not show.
    reconcile(full, previewed, ops) {
        const text = full.trim();
        if (text === "" || previewed)
            return;
        const shown = this.shownText().trim();
        if (shown === text || (shown !== "" && shown.indexOf(text) >= 0))
            return;
        if (shown !== "" && text.startsWith(shown)) {
            this.appendAgent(text.substring(shown.length), ops);
            return;
        }
        this.agentRow = -1;
        this.appendAgent(text, ops);
    }

    ensureTurn(effects) {
        if (!this.turnActive) {
            this.turnActive = true;
            this.resetTurn();
            effects.push({ type: "turnStarted" });
        }
    }

    // One event of the session the transcript belongs to.
    handle(event) {
        const ops = [];
        const effects = [];
        const p = event.payload !== null && typeof event.payload === "object" ? event.payload : {};
        switch (event.type) {
        case "message.start":
            this.beginTurn();
            effects.push({ type: "turnStarted" });
            break;
        case "message.delta":
            if (str(p.text) !== "") {
                this.ensureTurn(effects);
                this.appendAgent(p.text, ops);
            }
            break;
        case "message.interim": {
            // Commentary sealed beside tool calls: the text is final, the next
            // delta starts a new row.
            const text = str(p.text);
            if (text.trim() !== "") {
                this.ensureTurn(effects);
                const last = this.rows.length - 1;
                if (this.agentRow >= 0 && this.agentRow === last) {
                    if (this.rows[last].text.trim() !== text.trim())
                        this.setRow(last, { text: text.trim() }, ops);
                } else if (p.already_streamed !== true) {
                    this.addRow({ kind: "agent", text: text.trim(), title: "", status: "" }, ops);
                }
                this.agentRow = -1;
            }
            break;
        }
        case "reasoning.delta":
            if (str(p.text) !== "") {
                this.ensureTurn(effects);
                this.sawReasoning = true;
                this.appendThought(p.text, ops);
            }
            break;
        case "reasoning.available":
            // A finished reasoning block: shown only when none was streamed. It
            // can arrive after the answer began, but belongs above it.
            if (!this.sawReasoning && str(p.text).trim() !== "") {
                this.ensureTurn(effects);
                this.sawReasoning = true;
                const row = { kind: "thought", text: p.text.trim(), title: "", status: "" };
                let at = -1;
                for (let i = this.turnFirstRow; i < this.rows.length && at < 0; ++i) {
                    if (this.rows[i].kind === "agent")
                        at = i;
                }
                if (at < 0) {
                    this.agentRow = -1;
                    this.thoughtRow = this.addRow(row, ops);
                } else {
                    this.insertRow(at, row, ops);
                    this.thoughtRow = at;
                }
            }
            break;
        case "tool.start": {
            this.ensureTurn(effects);
            const index = this.addRow({
                kind: "tool",
                text: toolBody({ args: p.args, resultText: p.args_text }),
                title: toolTitle(p.name, p.context),
                status: "in_progress"
            }, ops);
            if (str(p.tool_id) !== "")
                this.tools.set(p.tool_id, index);
            this.agentRow = -1;
            this.thoughtRow = -1;
            break;
        }
        case "tool.complete": {
            this.ensureTurn(effects);
            const known = str(p.tool_id) !== "" && this.tools.has(p.tool_id);
            const row = {
                text: toolBody({ args: p.args, diff: p.inline_diff, summary: p.summary, resultText: p.result_text }),
                status: toolFailed(p.result) ? "failed" : "completed"
            };
            if (known) {
                this.setRow(this.tools.get(p.tool_id), row, ops);
            } else {
                this.addRow(Object.assign({ kind: "tool", title: toolTitle(p.name, "") }, row), ops);
                this.agentRow = -1;
                this.thoughtRow = -1;
            }
            break;
        }
        case "status.update":
            // Transient status lines (spinners, heartbeats) are not transcript;
            // everything else is worth one row, never two in a row.
            if (str(p.text).trim() !== "" && p.kind !== "status" && p.kind !== "heartbeat" && p.text !== this.lastNotice)
                this.addNotice(p.text.trim(), "", ops);
            break;
        case "notification.show":
            if (str(p.text).trim() !== "" && p.text !== this.lastNotice)
                this.addNotice(p.text.trim(), "", ops);
            break;
        case "error": {
            this.addNotice("error: " + (str(p.message) || "unknown error"), "", ops);
            if (this.turnActive) {
                this.turnActive = false;
                effects.push({ type: "turnFinished", outcome: "error" });
            }
            break;
        }
        case "message.complete": {
            const status = p.status === "error" || p.status === "interrupted" ? p.status : "complete";
            const text = str(p.text) !== "" ? p.text : stripAnsi(str(p.rendered));
            if (status === "error") {
                if (!isBareError(text, p.error))
                    this.reconcile(text, false, ops);
                this.addNotice(failureText(p), "", ops);
            } else {
                this.reconcile(text, p.response_previewed === true, ops);
            }
            if (str(p.warning).trim() !== "")
                this.addNotice(p.warning.trim(), "", ops);
            if (p.usage !== null && typeof p.usage === "object")
                effects.push({ type: "usage", usage: p.usage });
            if (this.turnActive)
                effects.push({ type: "turnFinished", outcome: status });
            this.turnActive = false;
            this.resetTurn();
            break;
        }
        case "session.info":
            effects.push({ type: "info", info: p });
            break;
        case "session.usage":
            if (p.usage !== null && typeof p.usage === "object")
                effects.push({ type: "usage", usage: p.usage });
            break;
        case "session.title":
            effects.push({ type: "title", sessionId: str(p.session_id), title: str(p.title) });
            break;
        case "request.cancel":
            if (str(p.id) !== "")
                effects.push({ type: "requestCancelled", id: p.id });
            break;
        case "approval.cancelled":
            effects.push({ type: "approvalCancelled", ids: Array.isArray(p.request_ids) ? p.request_ids.map(String) : [] });
            break;
        case "session.reclaimed":
            effects.push({ type: "reclaimed" });
            break;
        default:
            // thinking.delta is spinner text, not reasoning; the rest (skin,
            // todo, subagent and background events) has no place in a chat row.
            break;
        }
        return { ops: ops, effects: effects };
    }
}
