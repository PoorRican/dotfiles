// What the cbox panel user sees of a Hermes agent, as far as it is decided in the
// plain modules the QML adapter imports (configs/quickshell/cbox/hermes/*.mjs):
// how gateway messages are matched and framed, what rows a turn produces, what a
// slash command does, how requests from the agent are answered.
//
// Run: cd tests && bun test
//
// Fixtures in fixtures/cbox-shell-hermes/ are excerpts of wire logs captured from
// a real gateway (Hermes 0.21.5, contract 8) with everything that is not needed
// removed: no system prompt, no skin, no other sessions, no previews. Tool calls,
// approvals, clarifications and slash directives were never captured (the probe
// ran no tool and no skill); those frames are built here from the gateway's
// contract and marked "constructed".
import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";

import * as Rpc from "../configs/quickshell/cbox/hermes/rpc.mjs";
import * as Translate from "../configs/quickshell/cbox/hermes/translate.mjs";
import * as Slash from "../configs/quickshell/cbox/hermes/slash.mjs";
import * as Requests from "../configs/quickshell/cbox/hermes/requests.mjs";
import * as Shapes from "../configs/quickshell/cbox/hermes/shapes.mjs";

const fixtureDir = new URL("./fixtures/cbox-shell-hermes/", import.meta.url);

function fixture(name) {
    return readFileSync(new URL(name, fixtureDir), "utf8").split("\n").filter(l => l !== "").map(l => JSON.parse(l));
}

// An event frame as the gateway sends it.
function event(type, payload, session = "s1") {
    return { jsonrpc: "2.0", method: "event", params: { type, session_id: session, payload } };
}

function classified(frame) {
    return Rpc.classify(frame);
}

// Replays event frames into a transcript the way the adapter does, and keeps the
// row list the panel would show.
function play(frames, transcript = new Translate.Transcript()) {
    const effects = [];
    for (const frame of frames) {
        const c = classified(frame);
        if (c.kind !== "event" || c.sessionId === "")
            continue;
        const out = transcript.handle(c);
        effects.push(...out.effects);
    }
    return { rows: transcript.rows, effects, transcript };
}

describe("matching replies to requests", () => {
    function channel() {
        const sent = [];
        const events = [];
        const requests = [];
        const problems = [];
        let now = 1000;
        const ch = new Rpc.Channel({
            send: line => sent.push(JSON.parse(line)),
            onEvent: e => events.push(e),
            onRequest: r => requests.push(r),
            onProblem: p => problems.push(p),
            now: () => now
        }, { timeoutMs: 100 });
        return { ch, sent, events, requests, problems, advance: ms => { now += ms; } };
    }

    test("replies that arrive out of order and between events reach their own callers", () => {
        const { ch, sent, events } = channel();
        const got = {};
        ch.request("session.list", {}, (e, r) => { got.list = r; });
        ch.request("complete.slash", { text: "/he" }, (e, r) => { got.complete = r; });
        expect(sent.map(f => f.id)).toEqual([1, 2]);
        ch.feed(JSON.stringify(event("message.delta", { text: "x" })));
        ch.feed(JSON.stringify({ jsonrpc: "2.0", id: 2, result: { items: ["b"] } }));
        ch.feed(JSON.stringify({ jsonrpc: "2.0", id: 1, result: { sessions: ["a"] } }));
        expect(got).toEqual({ complete: { items: ["b"] }, list: { sessions: ["a"] } });
        expect(events.length).toBe(1);
        expect(ch.pending).toBe(0);
    });

    test("an error reply reaches the caller with its code and text", () => {
        const { ch } = channel();
        let error = null;
        ch.request("prompt.submit", {}, e => { error = e; });
        const frame = fixture("errors.jsonl")[0];
        ch.feed(JSON.stringify({ ...frame, id: 1 }));
        expect(error).toEqual({ code: 4001, message: "session not found" });
        expect(Rpc.isSessionNotFound(error)).toBe(true);
    });

    test("a gateway that does not know the method or the parameter is out of sync", () => {
        const [, unknownMethod, extraParam] = fixture("errors.jsonl");
        expect(Rpc.isOutOfSync(classified(unknownMethod).error)).toBe(true);
        expect(Rpc.isOutOfSync(classified(extraParam).error)).toBe(true);
        expect(Rpc.isOutOfSync({ code: 4001, message: "session not found" })).toBe(false);
        expect(Rpc.isOutOfSync({ code: 4015, message: "path required" })).toBe(false);
    });

    test("a request nobody answers fails after its deadline, and a late reply is ignored", () => {
        const { ch, advance, problems } = channel();
        let error = null;
        ch.request("session.list", {}, e => { error = e; });
        advance(50);
        ch.sweep();
        expect(error).toBeNull();
        advance(60);
        ch.sweep();
        expect(error.message).toContain("timed out");
        ch.feed(JSON.stringify({ jsonrpc: "2.0", id: 1, result: {} }));
        expect(problems.length).toBe(1);
    });

    test("a caller that throws does not keep the others from being told", () => {
        const { ch, problems } = channel();
        const told = [];
        ch.request("a", {}, () => { throw new Error("bad caller"); });
        ch.request("b", {}, e => told.push(e.message));
        ch.failAll("gateway exited");
        expect(told).toEqual(["gateway exited"]);
        expect(problems.length).toBe(1);
    });

    test("losing the transport fails everything still waiting", () => {
        const { ch } = channel();
        const errors = [];
        ch.request("a", {}, e => errors.push(e.message));
        ch.request("b", {}, e => errors.push(e.message));
        ch.failAll("gateway exited");
        expect(errors).toEqual(["gateway exited", "gateway exited"]);
        expect(ch.pending).toBe(0);
    });

    test("a request from the gateway is handed over and answered with its own id", () => {
        const { ch, sent, requests } = channel();
        ch.feed(JSON.stringify({ jsonrpc: "2.0", id: "srq-1a2b3c4d5e6f", method: "approval", params: { session_id: "s1" } }));
        expect(requests[0]).toMatchObject({ id: "srq-1a2b3c4d5e6f", method: "approval" });
        ch.respond("srq-1a2b3c4d5e6f", { choice: "deny" });
        expect(sent.at(-1)).toEqual({ jsonrpc: "2.0", id: "srq-1a2b3c4d5e6f", result: { choice: "deny" } });
    });

    test("a request with nobody to handle it is refused, not left hanging", () => {
        const sent = [];
        const ch = new Rpc.Channel({ send: line => sent.push(JSON.parse(line)) });
        ch.feed(JSON.stringify({ jsonrpc: "2.0", id: "srq-x", method: "tour", params: {} }));
        expect(sent[0].error.code).toBe(-32601);
    });

    test("garbage on the wire is reported and skipped", () => {
        const { ch, problems, events } = channel();
        ch.feed("not json at all");
        ch.feed("");
        ch.feed(JSON.stringify([1, 2]));
        expect(problems.length).toBe(2);
        expect(events.length).toBe(0);
    });

    test("events and the first frame are told apart", () => {
        const [ready] = fixture("gateway-ready.jsonl");
        expect(classified(ready)).toMatchObject({ kind: "event", type: "gateway.ready", sessionId: "" });
    });
});

describe("a turn in the transcript", () => {
    test("the captured turn shows the agent's answer once, and spinner text is not a thought", () => {
        const { rows, effects } = play(fixture("turn-ok.jsonl"));
        expect(rows.filter(r => r.kind === "agent")).toEqual([{ kind: "agent", text: "ok", title: "", status: "" }]);
        // A finished reasoning block counts only because no reasoning was streamed,
        // and although it arrives after the answer it is shown above it.
        expect(rows.map(r => r.kind)).toEqual(["thought", "agent"]);
        expect(rows[0].text).toBe("ok");
        expect(rows.some(r => r.text.includes("reasoning..."))).toBe(false);
        expect(effects.map(e => e.type)).toEqual(["turnStarted", "usage", "turnFinished"]);
        expect(effects.at(-1).outcome).toBe("complete");
        expect(effects[1].usage.context_max).toBe(500000);
    });

    test("a prompt the gateway turns down leaves no user row behind", () => {
        const t = new Translate.Transcript();
        t.reset([{ kind: "agent", text: "earlier", title: "", status: "" }]);
        t.user("send this");
        expect(t.retractUser(1, "send this")).toEqual([{ op: "remove", index: 1 }]);
        expect(t.rows.map(r => r.text)).toEqual(["earlier"]);
        // Not its row any more: nothing is removed.
        expect(t.retractUser(0, "send this")).toEqual([]);
    });

    test("a reasoning block that arrives late does not disturb the tool rows below it", () => {
        const t = new Translate.Transcript();
        t.handle({ type: "message.start", payload: {} });
        t.handle({ type: "message.delta", payload: { text: "Checking." } });
        t.handle({ type: "tool.start", payload: { tool_id: "t1", name: "terminal", context: "true" } });
        const late = t.handle({ type: "reasoning.available", payload: { text: "I should check." } });
        expect(late.ops[0]).toMatchObject({ op: "insert", index: 0 });
        t.handle({ type: "tool.complete", payload: { tool_id: "t1", name: "terminal", result: {} } });
        t.handle({ type: "message.delta", payload: { text: "Fine." } });
        expect(t.rows.map(r => [r.kind, r.status || r.text])).toEqual([
            ["thought", "I should check."], ["agent", "Checking."], ["tool", "completed"], ["agent", "Fine."]
        ]);
    });

    test("streamed text accumulates in one row", () => {
        const { rows } = play([
            event("message.start", {}),
            event("message.delta", { text: "Hel" }),
            event("message.delta", { text: "lo" }),
            event("message.delta", { text: ", world" }),
            event("message.complete", { text: "Hello, world", status: "complete" })
        ]);
        expect(rows.map(r => [r.kind, r.text])).toEqual([["agent", "Hello, world"]]);
    });

    test("reasoning streams into one thought row, before the answer", () => {
        const { rows } = play([
            event("message.start", {}),
            event("reasoning.delta", { text: "Let me " }),
            event("reasoning.delta", { text: "think." }),
            event("reasoning.available", { text: "Let me think." }),
            event("message.delta", { text: "Done." }),
            event("message.complete", { text: "Done.", status: "complete" })
        ]);
        expect(rows.map(r => [r.kind, r.text])).toEqual([["thought", "Let me think."], ["agent", "Done."]]);
    });

    // constructed from the gateway's contract: tool.start / tool.complete
    test("a tool call is one row that changes from running to completed", () => {
        const t = new Translate.Transcript();
        const first = t.handle({ type: "tool.start", payload: { tool_id: "t1", name: "terminal", context: "ls -la", args: { command: "ls -la" } } });
        expect(first.ops[0].row).toMatchObject({ kind: "tool", title: "terminal: ls -la", status: "in_progress" });
        const done = t.handle({ type: "tool.complete", payload: { tool_id: "t1", name: "terminal", args: { command: "ls -la" }, result: { output: "x", exit_code: 0 }, summary: "terminal 0.3s" } });
        expect(done.ops.length).toBe(1);
        expect(done.ops[0]).toMatchObject({ op: "set", index: 0, patch: { status: "completed" } });
        expect(done.ops[0].patch.text).toContain("terminal 0.3s");
        expect(t.rows.length).toBe(1);
    });

    test("a tool that reports an error is marked failed", () => {
        const t = new Translate.Transcript();
        t.handle({ type: "tool.start", payload: { tool_id: "t1", name: "read_file" } });
        const done = t.handle({ type: "tool.complete", payload: { tool_id: "t1", name: "read_file", result: { error: "no such file" } } });
        expect(done.ops[0].patch.status).toBe("failed");
    });

    test("text, a tool call, then more text stay in the order they happened", () => {
        const { rows } = play([
            event("message.start", {}),
            event("message.delta", { text: "Checking." }),
            event("tool.start", { tool_id: "t1", name: "terminal", context: "true" }),
            event("tool.complete", { tool_id: "t1", name: "terminal", result: {} }),
            event("message.delta", { text: "All fine." }),
            event("message.complete", { text: "Checking.All fine.", status: "complete" })
        ]);
        expect(rows.map(r => r.kind)).toEqual(["agent", "tool", "agent"]);
        expect(rows[2].text).toBe("All fine.");
    });

    test("a final text the stream never showed is added, once", () => {
        const { rows } = play([
            event("message.start", {}),
            event("message.complete", { text: "Whole answer at once.", status: "complete" })
        ]);
        expect(rows.map(r => r.text)).toEqual(["Whole answer at once."]);
        const again = play([
            event("message.start", {}),
            event("message.delta", { text: "Whole answer" }),
            event("message.complete", { text: "Whole answer at once.", status: "complete" })
        ]);
        expect(again.rows.map(r => r.text)).toEqual(["Whole answer at once."]);
    });

    test("a failed turn says why and finishes as an error", () => {
        const { rows, effects } = play([
            event("message.start", {}),
            event("message.complete", {
                text: "Error: 429 too many requests",
                status: "error",
                error: "429 too many requests",
                error_surface: { layer: "provider", code: "rate_limit", provider: "openai-codex", retryable: true }
            })
        ]);
        expect(rows.length).toBe(1);
        expect(rows[0].kind).toBe("notice");
        expect(rows[0].text).toContain("rate limit");
        expect(rows[0].text).toContain("429 too many requests");
        expect(effects.at(-1)).toEqual({ type: "turnFinished", outcome: "error" });
    });

    test("an interrupted turn keeps what was written and finishes as interrupted", () => {
        const { rows, effects } = play([
            event("message.start", {}),
            event("message.delta", { text: "Half an ans" }),
            event("message.complete", { text: "Half an ans", status: "interrupted" })
        ]);
        expect(rows.map(r => r.text)).toEqual(["Half an ans"]);
        expect(effects.at(-1).outcome).toBe("interrupted");
    });

    test("an error outside a turn is a notice, and ends a turn that was running", () => {
        const t = new Translate.Transcript();
        t.beginTurn();
        const out = t.handle({ type: "error", payload: { message: "agent init failed" } });
        expect(t.rows[0]).toMatchObject({ kind: "notice", text: "error: agent init failed" });
        expect(out.effects).toEqual([{ type: "turnFinished", outcome: "error" }]);
        const quiet = new Translate.Transcript();
        expect(quiet.handle({ type: "error", payload: { message: "x" } }).effects).toEqual([]);
    });

    test("status updates are notices, never twice in a row; spinner lines are not shown", () => {
        const t = new Translate.Transcript();
        t.handle({ type: "status.update", payload: { kind: "status", text: "thinking..." } });
        t.handle({ type: "status.update", payload: { kind: "compacting", text: "compacting context" } });
        t.handle({ type: "status.update", payload: { kind: "compacting", text: "compacting context" } });
        expect(t.rows.map(r => r.text)).toEqual(["compacting context"]);
    });

    test("an approval the gateway withdraws is reported to the adapter", () => {
        const t = new Translate.Transcript();
        expect(t.handle({ type: "request.cancel", payload: { id: "srq-1", method: "approval", reason: "interrupted" } }).effects)
            .toEqual([{ type: "requestCancelled", id: "srq-1" }]);
        expect(t.handle({ type: "approval.cancelled", payload: { request_ids: ["q1"] } }).effects)
            .toEqual([{ type: "approvalCancelled", ids: ["q1"] }]);
    });

    test("a resumed session shows its history in the panel's rows", () => {
        const [answer] = fixture("resume-answer.jsonl");
        const rows = Translate.historyRows(answer.result.messages);
        expect(rows).toEqual([
            { kind: "user", text: "Reply with exactly: ok", title: "", status: "" },
            { kind: "agent", text: "ok", title: "", status: "" }
        ]);
    });

    // constructed from the gateway's projected history
    test("history keeps reasoning, tool calls and system lines", () => {
        const rows = Translate.historyRows([
            { role: "user", text: "/executive-coaching Reply with exactly: ok" },
            { role: "assistant", text: "", reasoning: "I should reply." },
            { role: "tool", name: "terminal", context: "true", args: { command: "true" } },
            { role: "assistant", text: "ok" },
            { role: "system", text: "model switched" }
        ]);
        expect(rows.map(r => r.kind)).toEqual(["user", "thought", "tool", "agent", "notice"]);
        expect(rows[0].text).toBe("/executive-coaching Reply with exactly: ok");
        expect(rows[2]).toMatchObject({ title: "terminal: true", status: "completed" });
    });
});

describe("slash commands", () => {
    test("only a leading /word is a command", () => {
        expect(Slash.looksLikeSlash("/help")).toBe(true);
        expect(Slash.looksLikeSlash("/executive-coaching Reply with exactly: ok")).toBe(true);
        expect(Slash.looksLikeSlash("/usr/bin/ls -l")).toBe(false);
        expect(Slash.looksLikeSlash("please run /help")).toBe(false);
        expect(Slash.looksLikeSlash("hello")).toBe(false);
        expect(Slash.parseSlash("/Help  me now ")).toEqual({ name: "help", arg: "me now" });
    });

    test("a skill invocation shows its short form and sends the expanded message", () => {
        const directive = Slash.parseDirective({ type: "skill", name: "executive-coaching", message: "[SYSTEM: load skill ...] Reply with exactly: ok", display: "/executive-coaching Reply with exactly: ok" });
        const typed = "/executive-coaching Reply with exactly: ok";
        const [action] = Slash.planDirective(directive, "executive-coaching", "Reply with exactly: ok", typed);
        expect(action).toEqual({ type: "submit", message: "[SYSTEM: load skill ...] Reply with exactly: ok", shown: "/executive-coaching Reply with exactly: ok" });
        // No short form from the gateway: what the user typed, never the scaffolding.
        const bare = Slash.parseDirective({ type: "skill", name: "x", message: "[SYSTEM: scaffolding]" });
        expect(Slash.planDirective(bare, "x", "", "/x").at(0).shown).toBe("/x");
    });

    test("a skill answer without a message shows what is wrong instead of sending nothing", () => {
        const directive = Slash.parseDirective({ type: "skill", name: "x" });
        expect(Slash.planDirective(directive, "x", "", "/x")).toEqual([{ type: "show", text: "/x: skill payload missing message" }]);
    });

    test("a bundle shows its notice, then sends its message", () => {
        const directive = Slash.parseDirective({ type: "send", message: "do the bundle", notice: "loaded 3 skills", display: "/bundle" });
        expect(Slash.planDirective(directive, "bundle", "", "/bundle")).toEqual([
            { type: "show", text: "loaded 3 skills" },
            { type: "submit", message: "do the bundle", shown: "/bundle" }
        ]);
    });

    test("output is shown, an alias runs the other command with the same argument, a prefill goes to the composer", () => {
        expect(Slash.planDirective(Slash.parseDirective({ type: "exec", output: "all good" }), "x", "", "/x"))
            .toEqual([{ type: "show", text: "all good" }]);
        expect(Slash.planDirective(Slash.parseDirective({ type: "plugin", output: "" }), "x", "", "/x"))
            .toEqual([{ type: "show", text: "(no output)" }]);
        expect(Slash.planDirective(Slash.parseDirective({ type: "alias", target: "reset" }), "clear", "now", "/clear now"))
            .toEqual([{ type: "alias", text: "/reset now" }]);
        expect(Slash.planDirective(Slash.parseDirective({ type: "prefill", message: "/plan ", notice: "fill in the task" }), "plan", "", "/plan"))
            .toEqual([{ type: "show", text: "fill in the task" }, { type: "prefill", text: "/plan " }]);
    });

    test("an answer that is no directive is output", () => {
        expect(Slash.parseDirective({ output: "text" })).toBeNull();
        expect(Slash.parseDirective({ type: "mystery" })).toBeNull();
        expect(Slash.outputText({ output: "text", warning: "could not mirror" })).toBe("warning: could not mirror\ntext");
        expect(Slash.outputText({})).toBe("(no output)");
    });

    test("a command the gateway will not run itself falls back to dispatch, other failures do not", () => {
        expect(Slash.shouldFallbackToDispatch({ code: 4018, message: "skill command: use command.dispatch for /executive-coaching" })).toBe(true);
        expect(Slash.shouldFallbackToDispatch({ code: 4018, message: "snapshot restore mutates live config/state; use command.dispatch for /snapshot restore" })).toBe(true);
        expect(Slash.shouldFallbackToDispatch({ code: 4018, message: "not a worker command" })).toBe(false);
        expect(Slash.shouldFallbackToDispatch({ code: 5030, message: "slash worker exited" })).toBe(false);
        expect(Slash.shouldFallbackToDispatch({ code: -1, message: "slash.exec timed out" })).toBe(false);
        expect(Slash.shouldFallbackToDispatch({ code: -1, message: "weird" })).toBe(true);
    });

    test("typing /model with a name switches for this session only", () => {
        expect(Slash.sessionModelArg("gpt-5.5")).toBe("gpt-5.5 --session");
        expect(Slash.sessionModelArg("gpt-5.5 --provider openai-codex --global")).toBe("gpt-5.5 --provider openai-codex --session");
        expect(Slash.sessionModelArg("")).toBe("");
    });

    test("completion is asked for only where a slash token is being typed", () => {
        expect(Slash.completionTarget("hello")).toBeNull();
        expect(Slash.completionTarget("/usr/bin")).toBeNull();
        expect(Slash.completionTarget("/model gpt")).toBeNull();
        expect(Slash.completionTarget("/he")).toEqual({ rpcText: "/he", from: 0, skillsOnly: false });
        expect(Slash.completionTarget("/skill ")).toEqual({ rpcText: "/skill ", from: 0, skillsOnly: false });
        expect(Slash.completionTarget("ask /exec")).toEqual({ rpcText: "/exec", from: 4, skillsOnly: true });
    });
});

describe("answering the agent", () => {
    // constructed from the gateway's contract: approval
    test("an approval shows the command and the choices the gateway offered", () => {
        const c = Requests.classify("srq-1", "approval", {
            session_id: "s1",
            request_id: "q1",
            command: "rm -rf build",
            description: "recursive delete",
            choices: ["once", "session", "always", "deny"],
            tool_name: "terminal"
        });
        expect(c.type).toBe("approval");
        expect(c.queueId).toBe("q1");
        expect(c.request).toEqual({
            id: "srq-1",
            title: "recursive delete",
            detail: "rm -rf build",
            choices: [
                { id: "once", label: "Allow once", kind: "allow_once" },
                { id: "session", label: "Allow for session", kind: "allow_session" },
                { id: "always", label: "Always allow", kind: "allow_always" },
                { id: "deny", label: "Deny", kind: "deny" }
            ]
        });
        expect(Requests.approvalReply("once")).toEqual({ choice: "once" });
    });

    test("an approval always offers a way to say no, and never an unknown way to say yes", () => {
        const c = Requests.classify("srq-2", "approval", { choices: ["once", "forever"] });
        expect(c.request.choices.map(x => x.id)).toEqual(["once", "deny"]);
        expect(c.request.title).toBe("run a command");
    });

    // constructed from the gateway's contract: clarify
    test("a clarification becomes questions with their choices", () => {
        const c = Requests.classify("srq-3", "clarify", {
            session_id: "s1",
            questions: [
                { qid: "q1", question: "Which file?", choices: ["a", "b"], multi_select: false },
                { qid: "q2", question: "Which sections?", choices: ["x", "y"], multi_select: true },
                { qid: "q3", question: "Anything else?", choices: [] },
                { qid: "", question: "dropped" }
            ]
        });
        expect(c.type).toBe("question");
        expect(c.request.items).toEqual([
            { id: "q1", text: "Which file?", choices: ["a", "b"], multi: false },
            { id: "q2", text: "Which sections?", choices: ["x", "y"], multi: true },
            { id: "q3", text: "Anything else?", choices: [], multi: false }
        ]);
    });

    test("answers go back as the gateway takes them: text, a JSON array for several, null for skipped", () => {
        const items = [
            { id: "q1", multi: false },
            { id: "q2", multi: true },
            { id: "q3", multi: false },
            { id: "q4", multi: true }
        ];
        // q1 is a typed answer outside the choices, which Hermes allows too.
        const reply = Requests.questionReply(items, { q1: "my own words", q2: ["x", "y"], q3: "  ", q4: [] });
        expect(reply).toEqual({ answers: { q1: "my own words", q2: "[\"x\",\"y\"]", q3: null, q4: null } });
        expect(Requests.questionReply(items, undefined).answers.q1).toBeNull();
    });

    test("a question with nothing to ask is cancelled with an empty reply", () => {
        expect(Requests.classify("srq-4", "clarify", { questions: [] })).toEqual({ type: "decline", result: {}, notice: "" });
    });

    test("a request for a secret, sudo or vault value is declined with a notice", () => {
        for (const method of ["sudo", "secret", "vault.unlock_prompt", "vault.save_login", "vault.code", "display.install.sudo"]) {
            const c = Requests.classify("srq-5", method, { env_var: "API_KEY" });
            expect(c.type).toBe("decline");
            expect(c.result).toEqual({ value: "" });
            expect(c.notice).toContain("declined");
        }
        expect(Requests.classify("srq-6", "secret", { env_var: "API_KEY" }).notice).toContain("API_KEY");
    });

    test("requests for windows this panel does not have are refused as not shown; anything else as unknown", () => {
        for (const method of ["preview.act", "preview.read", "terminal.read", "window.read", "tour"])
            expect(Requests.classify("srq-7", method, {})).toMatchObject({ type: "refuse", code: Requests.NOT_SHOWN });
        expect(Requests.classify("srq-8", "brand.new.method", {})).toEqual({
            type: "refuse", code: -32601, message: "no handler for server request: brand.new.method"
        });
    });
});

describe("what the panel reads", () => {
    test("typing /he offers the commands, replacing from the slash", () => {
        const [he] = fixture("completions.jsonl");
        const answer = Shapes.completionAnswer("/he", Slash.completionTarget("/he"), he.result);
        expect(answer.query).toBe("/he");
        expect(answer.replaceFrom).toBe(0);
        expect(answer.items.map(i => i.insert)).toEqual(["/heartbeat", "/help"]);
        expect(answer.items[0]).toMatchObject({ label: "/heartbeat", kind: "command" });
        expect(answer.items[0].description).toContain("recurring prompt");
    });

    test("skills are offered as skills because the gateway says so", () => {
        const [, exec] = fixture("completions.jsonl");
        const answer = Shapes.completionAnswer("/exec", Slash.completionTarget("/exec"), exec.result);
        expect(answer.items.map(i => [i.insert, i.kind])).toEqual([["/plan", "command"], ["/executive-coaching", "skill"]]);
        // The kind is data: the same item without the glyph is still a skill, a command with it is not.
        const result = { items: [
            { text: "plain", display: "/plain", meta: "no marker", kind: "skill" },
            { text: "lookalike", display: "/lookalike", meta: "\u26a1 looks like a skill", kind: "command" }
        ], replace_from: 1 };
        const kinds = Shapes.completionAnswer("/", Slash.completionTarget("/"), result).items.map(i => i.kind);
        expect(kinds).toEqual(["skill", "command"]);
    });

    test("arguments are replaced from where the gateway says", () => {
        const answer = Shapes.completionAnswer("/skill l", Slash.completionTarget("/skill l"), { items: [{ text: "list", display: "list", meta: "", kind: "command" }], replace_from: 7 });
        expect(answer.replaceFrom).toBe(7);
        expect(answer.items[0]).toMatchObject({ insert: "list", kind: "argument" });
        const [, , none] = fixture("completions.jsonl");
        expect(Shapes.completionAnswer("/skill ", Slash.completionTarget("/skill "), none.result).items).toEqual([]);
    });

    test("a /skill typed in the middle of a message offers skills only", () => {
        const [, exec] = fixture("completions.jsonl");
        const text = "ask for /exec";
        const answer = Shapes.completionAnswer(text, Slash.completionTarget(text), exec.result);
        expect(answer.items.map(i => i.insert)).toEqual(["/executive-coaching"]);
        expect(answer.replaceFrom).toBe(8);
        expect(text.slice(0, answer.replaceFrom) + answer.items[0].insert).toBe("ask for /executive-coaching");
    });

    test("the skill list drops the marker in front of descriptions and sorts by name", () => {
        const skills = Shapes.skillsFromCompletions({ items: [
            { text: "zeta", meta: "\u26a1 Last one.", kind: "skill" },
            { text: "help", meta: "Show help", kind: "command" },
            { text: "alpha", meta: "\u25a3 A bundle (3 skills)", kind: "skill" },
            { text: "alpha", meta: "duplicate", kind: "skill" }
        ] });
        expect(skills).toEqual([
            { name: "alpha", description: "A bundle (3 skills)" },
            { name: "zeta", description: "Last one." }
        ]);
    });

    test("the session picker shows one short line per session", () => {
        const [list] = fixture("session-list.jsonl");
        expect(Shapes.sessionRows(list.result)).toEqual([{
            id: "20261121_203612_dfe08f",
            title: "Reply with exactly: ok",
            detail: "2 messages \u00b7 Reply with exactly: ok",
            updatedAt: 1795318575.6003177
        }]);
        const long = Shapes.sessionRows({ sessions: [{ id: "x", title: "Named", preview: "word ".repeat(60), message_count: 1, started_at: 1 }] })[0];
        expect(long.title).toBe("Named");
        expect(long.detail.length).toBeLessThan(90);
        expect(long.detail.startsWith("1 message \u00b7")).toBe(true);
    });

    test("models are listed across providers and switched for the session only", () => {
        const [options] = fixture("model-options.jsonl");
        const catalog = Shapes.modelCatalog(options.result);
        expect(catalog.current).toBe("openai-codex:gpt-6.1-sol");
        expect(catalog.models[0]).toEqual({ id: "openai-codex:gpt-6.1-sol", name: "gpt-6.1-sol", description: "ChatGPT or Codex Subscription" });
        expect(catalog.models.length).toBe(options.result.providers.reduce((n, p) => n + p.models.length, 0));
        expect(Shapes.modelValue(catalog.lookup["openai-codex:gpt-5.5"])).toBe("gpt-5.5 --provider openai-codex --session");
    });

    test("a model the session was switched away from stays in the list so it can be switched back", () => {
        // The gateway lists the session's own model on top of the provider's catalogue.
        const first = Shapes.modelCatalog({ providers: [{ slug: "p", name: "P", models: ["default-model", "other"] }], provider: "p", model: "default-model" });
        const after = Shapes.modelCatalog({ providers: [{ slug: "p", name: "P", models: ["other", "third"] }], provider: "p", model: "other" }, first);
        expect(after.models.map(m => m.name)).toEqual(["other", "third", "default-model"]);
        expect(after.current).toBe("p:other");
        expect(Shapes.modelValue(after.lookup["p:default-model"])).toBe("default-model --provider p --session");
    });

    test("the session's current model is listed even when the catalogue leaves it out", () => {
        const catalog = Shapes.modelCatalog({ providers: [{ slug: "p", name: "P", models: ["a"] }], provider: "p", model: "custom" });
        expect(catalog.models.map(m => m.id)).toEqual(["p:a", "p:custom"]);
    });

    test("a dead gateway's reason is the stderr line that looks like a failure", () => {
        expect(Shapes.diagnosis(["Skill 'plan' collides", "Traceback (most recent call last):", "[gateway-exit] stdin EOF (peer closed)"])).toBe("[gateway-exit] stdin EOF (peer closed)");
        expect(Shapes.diagnosis(["state.db: linked SQLite is vulnerable"])).toBe("");
        expect(Shapes.diagnosis(["cbox-shell launch-gateway: 'hermes' is not on PATH"])).toContain("not on PATH");
    });

    test("context use comes from the usage the gateway reports, and is unknown until it does", () => {
        const [usage] = fixture("session-usage.jsonl");
        expect(Shapes.usageFrom(usage.result)).toEqual({ used: 21383, size: 500000 });
        expect(Shapes.usageFrom({ input: 0, output: 0, total: 0 })).toBeNull();
        expect(Shapes.usageFrom(null)).toBeNull();
    });

    test("the session answer names the durable session, not the process's id", () => {
        const [answer] = fixture("resume-answer.jsonl");
        expect(answer.result.session_id).not.toBe("20261121_203612_dfe08f");
        expect(Shapes.durableId(answer.result)).toBe("20261121_203612_dfe08f");
    });
});

describe("version check", () => {
    test("the version this was written for raises no notice", () => {
        const [info] = fixture("session-info.jsonl");
        expect(info.params.payload.desktop_contract).toBe(8);
        expect(Shapes.versionNotice(info.params.payload)).toBe("");
    });

    test("another contract or version is said once, in one text", () => {
        const notice = Shapes.versionNotice({ desktop_contract: 9, version: "0.22.0" });
        expect(notice).toContain("contract 9");
        expect(notice).toContain("Hermes 0.22.0");
        expect(notice).toContain("keeps running");
        expect(Shapes.versionNotice({ desktop_contract: 8, version: "0.21.6" })).toContain("0.21.6");
    });

    test("the first, lazy snapshot has no version yet and says nothing", () => {
        expect(Shapes.versionNotice({ desktop_contract: 9 })).toBe("");
    });
});

describe("the remembered session", () => {
    test("the session of a directory is remembered and found again", () => {
        let file = "";
        file = Shapes.rememberSession(file, "/home/swe", "20261121_203612_dfe08f");
        file = Shapes.rememberSession(file, "/home/swe/work", "20261122_090000_aaaaaa");
        expect(Shapes.storedSession(file, "/home/swe")).toBe("20261121_203612_dfe08f");
        expect(Shapes.storedSession(file, "/home/swe/work")).toBe("20261122_090000_aaaaaa");
        expect(Shapes.storedSession(file, "/elsewhere")).toBe("");
    });

    test("a gone session is forgotten for its directory only", () => {
        let file = Shapes.rememberSession("", "/a", "1");
        file = Shapes.rememberSession(file, "/b", "2");
        file = Shapes.forgetSession(file, "/a");
        expect(Shapes.storedSession(file, "/a")).toBe("");
        expect(Shapes.storedSession(file, "/b")).toBe("2");
    });

    test("a damaged or missing file remembers nothing and is replaced cleanly", () => {
        expect(Shapes.storedSession("", "/a")).toBe("");
        expect(Shapes.storedSession("{not json", "/a")).toBe("");
        expect(Shapes.storedSession("[1,2]", "/a")).toBe("");
        expect(Shapes.storedSession(Shapes.rememberSession("{not json", "/a", "1"), "/a")).toBe("1");
    });

    test("an agent id cannot escape the state directory", () => {
        expect(Shapes.storeFileName("executive-assistant")).toBe("sessions-executive-assistant.json");
        expect(Shapes.storeFileName("../../etc/x y")).toBe("sessions-.._.._etc_x_y.json");
    });
});
