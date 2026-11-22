// JSON-RPC 2.0 framing and request bookkeeping for the Hermes front-end gateway.
//
// No I/O and no timers: the owner supplies `send(line)` (one JSON object per
// frame, whatever carries it: a pipe today, possibly a WebSocket later), feeds
// every received frame to `feed(line)` and calls `sweep()` now and then to
// expire requests nobody answered. Imported by QML and by `bun test`.
//
// Frame kinds as the gateway speaks them:
//   request       { id, method, params }          either direction
//   response      { id, result } | { id, error }  answers a request of the other side
//   event         { method: "event", params: { type, session_id, payload, seq } }
// A response and the events around it have no ordering contract, and responses
// to different requests can overtake each other: match by id, never by position.

// Code and text of an error reply, in the shape the rest of the adapter uses.
export function makeError(code, message) {
    return { code: typeof code === "number" ? code : -1, message: String(message ?? "") };
}

function errorOf(raw) {
    if (raw !== null && typeof raw === "object")
        return makeError(raw.code, raw.message);
    return makeError(-1, raw);
}

// The gateway answers calls its Hermes does not know (-32601) or params it does
// not accept (4000, "Extra inputs are not permitted") with text saying that
// client and backend are out of sync. Hermes's own TUI keys on the same shapes.
export function isOutOfSync(error) {
    if (!error)
        return false;
    if (error.code === -32601)
        return true;
    return error.code === 4000 && /Extra inputs are not permitted|^unknown method:|out of sync/i.test(error.message);
}

export function isSessionNotFound(error) {
    return !!error && (error.code === 4001 || /session not found/i.test(error.message));
}

export function isSessionBusy(error) {
    return !!error && /session busy|waiting for model response/i.test(error.message);
}

// Sorts a decoded frame into what the owner has to do with it.
export function classify(frame) {
    if (frame === null || typeof frame !== "object" || Array.isArray(frame))
        return { kind: "invalid" };
    const hasId = frame.id !== undefined && frame.id !== null;
    if (typeof frame.method === "string") {
        if (!hasId) {
            if (frame.method !== "event")
                return { kind: "notification", method: frame.method, params: frame.params };
            const p = frame.params !== null && typeof frame.params === "object" ? frame.params : {};
            return {
                kind: "event",
                type: typeof p.type === "string" ? p.type : "",
                sessionId: typeof p.session_id === "string" ? p.session_id : "",
                payload: p.payload !== null && typeof p.payload === "object" ? p.payload : {},
                seq: typeof p.seq === "number" ? p.seq : null
            };
        }
        if (!("result" in frame) && !("error" in frame)) {
            return {
                kind: "request",
                id: frame.id,
                method: frame.method,
                params: frame.params !== null && typeof frame.params === "object" ? frame.params : {}
            };
        }
    }
    if (hasId && ("result" in frame || "error" in frame))
        return { kind: "response", id: frame.id, result: frame.result, error: "error" in frame ? errorOf(frame.error) : null };
    return { kind: "invalid" };
}

export class Channel {
    // handlers: { send(line), onEvent(event), onRequest(request), onProblem(text), now() }
    constructor(handlers, options) {
        this.h = handlers;
        this.timeoutMs = options && options.timeoutMs ? options.timeoutMs : 120000;
        this.nextId = 1;
        this.waiting = new Map();
    }

    get pending() {
        return this.waiting.size;
    }

    now() {
        return this.h.now ? this.h.now() : Date.now();
    }

    // `done(error, result)` runs exactly once: with the reply, with an error
    // reply, with a timeout error after `sweep()`, or with the failure passed
    // to `failAll()`. Returns the request id.
    request(method, params, done, timeoutMs) {
        const id = this.nextId++;
        this.waiting.set(id, {
            method: method,
            done: done || null,
            deadline: this.now() + (timeoutMs || this.timeoutMs)
        });
        this.h.send(JSON.stringify({ jsonrpc: "2.0", id: id, method: method, params: params || {} }));
        return id;
    }

    // Answers a request the server sent us (`id` is the server's, kept as is).
    respond(id, result) {
        this.h.send(JSON.stringify({ jsonrpc: "2.0", id: id, result: result }));
    }

    respondError(id, code, message) {
        this.h.send(JSON.stringify({ jsonrpc: "2.0", id: id, error: makeError(code, message) }));
    }

    // One received frame. Never throws: a frame that does not parse is
    // reported through `onProblem` and dropped.
    feed(line) {
        const text = typeof line === "string" ? line.trim() : "";
        if (text === "")
            return;
        let frame;
        try {
            frame = JSON.parse(text);
        } catch (e) {
            this.problem("not JSON: " + text.substring(0, 120));
            return;
        }
        const c = classify(frame);
        switch (c.kind) {
        case "response":
            this.settle(c);
            break;
        case "event":
            if (this.h.onEvent)
                this.h.onEvent(c);
            break;
        case "request":
            if (this.h.onRequest)
                this.h.onRequest(c);
            else
                this.respondError(c.id, -32601, "no handler for server request: " + c.method);
            break;
        case "notification":
            break;
        default:
            this.problem("unrecognised frame: " + text.substring(0, 120));
        }
    }

    settle(response) {
        const entry = this.waiting.get(response.id);
        if (!entry) {
            // Answered after its deadline, or an id we never used.
            this.problem("reply to unknown request " + response.id);
            return;
        }
        this.waiting.delete(response.id);
        this.finish(entry, response.error, response.error ? null : response.result);
    }

    // Fails the requests whose deadline has passed.
    sweep() {
        const now = this.now();
        const expired = [];
        this.waiting.forEach((entry, id) => {
            if (entry.deadline <= now)
                expired.push(id);
        });
        for (const id of expired) {
            const entry = this.waiting.get(id);
            this.waiting.delete(id);
            this.finish(entry, makeError(-1, entry.method + " timed out"), null);
        }
    }

    // The transport is gone: nothing sent so far will be answered.
    failAll(message) {
        const entries = Array.from(this.waiting.values());
        this.waiting.clear();
        for (const entry of entries) {
            this.finish(entry, makeError(-1, message), null);
        }
    }

    // Runs a request's callback; one that throws must not stop the others.
    finish(entry, error, result) {
        if (!entry.done)
            return;
        try {
            entry.done(error, result);
        } catch (e) {
            this.problem("callback for " + entry.method + " threw: " + e);
        }
    }

    problem(text) {
        if (this.h.onProblem)
            this.h.onProblem(text);
    }
}
