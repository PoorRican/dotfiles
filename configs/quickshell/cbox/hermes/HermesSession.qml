pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.agent
import "rpc.mjs" as Rpc
import "translate.mjs" as Translate
import "slash.mjs" as Slash
import "requests.mjs" as Requests
import "shapes.mjs" as Shapes

// One conversation with a Hermes profile, over Hermes's own front-end gateway
// (the JSON-RPC the Hermes TUI speaks), run as one child process per profile:
// hermes/launch-gateway, carried by GatewayProcess.qml. Everything about
// Hermes's wire format stops in this directory: rpc.mjs frames and matches
// messages, translate.mjs turns events into transcript rows, slash.mjs and
// requests.mjs hold the decisions about slash commands and server requests,
// shapes.mjs the neutral shapes the GUI reads. This file connects them.
//
// Lifecycle: start() launches the gateway; its first frame says it is ready;
// then the remembered session for `cwd` is resumed (or a new one created) and
// the session is `ready`. If the gateway dies it is restarted with backoff and
// the session resumed again.
AgentSession {
    id: root

    // ---- connection state ------------------------------------------------------

    property bool wanted: false
    // Latched from the first failure of a streak until `ready` again, so a streak
    // of retries shows as one `error` state instead of flickering.
    property bool failing: false
    // A failure retrying cannot fix (the gateway and this adapter disagree).
    property bool fatal: false
    property string failText: ""
    property int attempt: 0
    readonly property var backoffMs: [1000, 2000, 4000, 8000, 15000, 30000]
    // down | starting | handshake | opening | live
    property string link: "down"
    // The gateway's id for the session in this process; sessionId is the durable one.
    property string runtimeId: ""
    property int generation: 0
    property string pendingNotice: ""
    property bool versionChecked: false
    property var modelLookup: ({})
    // Session events that arrived before the answer that names their session.
    property var openBuffer: []
    // Requests the gateway is waiting on, by its request id:
    // { kind: "approval", queueId } | { kind: "question", items } | { kind: "local", resume }
    property var served: ({})
    property int localCounter: 0
    property var channel: null
    property var transcript: null
    property string wantedCompletion: ""
    property var wantedTarget: null
    property bool completionBusy: false

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") || "") + "/.local/state") + "/cbox-shell"

    function log(text: string): void {
        console.log("hermes[" + agentId + "] " + text);
    }

    // ---- AgentSession interface ----------------------------------------------------

    function start(): void {
        wanted = true;
        if (link === "down" && !gw.running && !backoff.running)
            launch();
    }

    function stop(): void {
        wanted = false;
        failing = false;
        fatal = false;
        attempt = 0;
        backoff.stop();
        ready.stop();
        if (gw.running || link !== "down") {
            gw.stop();
        } else {
            errorText = "";
            state = "stopped";
        }
    }

    // Plain text is a prompt; text that looks like a slash command is one.
    function send(text: string): void {
        const typed = text.trim();
        if (typed === "")
            return;
        if (link !== "live") {
            addNotice("not connected yet; the message was not sent", "error");
            composerTextOffered(typed);
            return;
        }
        if (Slash.looksLikeSlash(typed))
            runSlash(typed, 0, typed);
        else
            submit(typed, typed, typed);
    }

    function cancel(): void {
        if (state !== "working" || link !== "live")
            return;
        channel.request("session.interrupt", { session_id: runtimeId }, err => {
            if (err)
                reportError("cancel failed", err);
        });
    }

    function newSession(): void {
        if (link === "live")
            createSession("", "");
    }

    function loadSession(id: string): void {
        if (link === "live" && id !== "" && id !== sessionId)
            resumeSession(id, "");
    }

    function refreshSessions(): void {
        if (link !== "live")
            return;
        const gen = generation;
        channel.request("session.list", { limit: 50 }, (err, res) => {
            if (gen !== generation)
                return;
            if (err)
                log("session.list failed: " + err.message);
            else
                sessions = Shapes.sessionRows(res);
        });
    }

    // The answer lands in `completions`. Text without a slash token is answered
    // at once and empty; the rest waits a moment for more typing and is asked
    // of the gateway one request at a time.
    function requestCompletions(text: string): void {
        const target = Slash.completionTarget(text);
        if (target === null || link !== "live") {
            wantedCompletion = "";
            wantedTarget = null;
            completions = { query: text, replaceFrom: 0, items: [] };
            return;
        }
        wantedCompletion = text;
        wantedTarget = target;
        completionTimer.restart();
    }

    function fetchCompletions(): void {
        if (completionBusy || wantedCompletion === "" || link !== "live")
            return;
        const text = wantedCompletion;
        const target = wantedTarget;
        const gen = generation;
        completionBusy = true;
        channel.request("complete.slash", { text: target.rpcText, session_id: runtimeId }, (err, res) => {
            root.completionBusy = false;
            if (gen !== root.generation)
                return;
            if (err) {
                root.log("complete.slash failed: " + err.message);
                if (text === root.wantedCompletion)
                    root.completions = { query: text, replaceFrom: 0, items: [] };
            } else if (text === root.wantedCompletion) {
                root.completions = Shapes.completionAnswer(text, target, res);
            }
            if (root.wantedCompletion !== text && root.wantedCompletion !== "")
                root.completionTimer.restart();
        });
    }

    // The gateway's own slash catalogue, session-scoped (project skills included).
    function refreshSkills(): void {
        if (link !== "live") {
            Qt.callLater(() => {
                root.skills = root.skills.slice();
            });
            return;
        }
        const gen = generation;
        channel.request("complete.slash", { text: "/", session_id: runtimeId }, (err, res) => {
            if (gen !== root.generation)
                return;
            if (err) {
                root.log("skill list failed: " + err.message);
                root.skills = root.skills.slice();
            } else {
                root.skills = Shapes.skillsFromCompletions(res);
            }
        });
    }

    // Session-scoped switch: the gateway is told `--session`, never a global or
    // persistent change.
    function setModel(id: string): void {
        const entry = modelLookup[id];
        if (entry === undefined) {
            addNotice("unknown model: " + id, "model");
            return;
        }
        switchModel(Shapes.modelValue(entry), id, false);
    }

    // The gateway offers no coherent session-scoped set of modes (its approval
    // mode is a persistent global setting), so `modes` stays empty.
    function setMode(id: string): void {
        log("setMode(" + id + "): this agent has no modes");
    }

    function answerApproval(id: string, choiceId: string): void {
        const entry = served[id];
        if (entry !== undefined && entry.kind === "approval") {
            delete served[id];
            channel.respond(id, Requests.approvalReply(choiceId));
        }
        retractRequest(id);
    }

    function answerQuestion(id: string, answers: var): void {
        const entry = served[id];
        if (entry !== undefined) {
            delete served[id];
            if (entry.kind === "question")
                channel.respond(id, Requests.questionReply(entry.items, answers));
            else if (entry.kind === "local" && answers && answers.confirm === "Switch anyway")
                entry.resume();
        }
        retractRequest(id);
    }

    // Declining answers the gateway with an empty reply, which cancels it.
    function dismissQuestion(id: string): void {
        const entry = served[id];
        if (entry !== undefined) {
            delete served[id];
            if (entry.kind === "question")
                channel.respond(id, {});
        }
        retractRequest(id);
    }

    // ---- transcript ---------------------------------------------------------------

    function applyOps(ops: var): void {
        for (let i = 0; i < ops.length; ++i) {
            const op = ops[i];
            if (op.op === "reset") {
                messages.clear();
                for (let r = 0; r < op.rows.length; ++r)
                    messages.append(op.rows[r]);
            } else if (op.op === "remove") {
                messages.remove(op.index);
            } else if (op.op === "insert") {
                messages.insert(op.index, op.row);
            } else if (op.op === "add") {
                messages.append(op.row);
            } else if (op.op === "set") {
                for (const key in op.patch)
                    messages.setProperty(op.index, key, op.patch[key]);
            }
        }
    }

    function addNotice(text: string, title: string): void {
        applyOps(transcript.notice(text, title));
    }

    // The base type's helpers (the approvals policy notes its decisions with
    // it) add rows here too, through the transcript, so that its mirror of the
    // list keeps matching it.
    function addRow(kind: string, text: string, title: string, status: string): void {
        applyOps(transcript.append({ kind: kind, text: text, title: title, status: status }));
    }

    // A failed call the user would otherwise not hear about. A gateway that is
    // gone explains itself; one that disagrees with this adapter is an error state.
    function reportError(what: string, err: var): void {
        if (link === "down" || !wanted)
            return;
        if (Rpc.isOutOfSync(err))
            fail(err.message, true);
        else
            addNotice(what + ": " + err.message, "error");
    }

    // ---- launching and recovering ---------------------------------------------------

    function launch(): void {
        fatal = false;
        failText = "";
        versionChecked = false;
        link = "starting";
        if (!failing) {
            errorText = "";
            state = "connecting";
        }
        Quickshell.execDetached(["mkdir", "-p", stateDir]);
        ready.restart();
        gw.start();
    }

    // Gives up on this gateway process; the exit handler decides about a retry.
    function fail(text: string, permanent: bool): void {
        failing = true;
        fatal = permanent;
        failText = text;
        errorText = text;
        state = "error";
        ready.stop();
        gw.stop();
    }

    function onGatewayClosed(code: int): void {
        ready.stop();
        stable.stop();
        link = "down";
        channel.failAll("gateway exited");
        runtimeId = "";
        openBuffer = [];
        completionBusy = false;
        clearRequests();
        if (!wanted) {
            state = "stopped";
            errorText = "";
            failing = false;
            return;
        }
        let detail = failText;
        failText = "";
        if (detail === "") {
            const how = gw.crashed ? "the gateway was killed (signal " + code + ")"
                : code === 78 ? "the gateway could not be started" : "the gateway exited (code " + code + ")";
            const why = Shapes.diagnosis(gw.stderrTail);
            detail = how + (why !== "" ? ": " + why : "");
        }
        failing = true;
        errorText = detail;
        state = "error";
        if (fatal)
            return;
        pendingNotice = "gateway restarted after: " + detail;
        backoff.interval = backoffMs[Math.min(attempt, backoffMs.length - 1)];
        attempt++;
        backoff.restart();
    }

    function onFrameReady(payload: var): void {
        if (link !== "starting")
            return;
        ready.stop();
        link = "handshake";
        channel.request("client.capabilities", { server_requests: true }, err => {
            if (err && Rpc.isOutOfSync(err)) {
                root.fail(err.message, true);
                return;
            }
            if (err)
                root.log("client.capabilities failed: " + err.message);
            root.openSession();
        });
    }

    // ---- the session ------------------------------------------------------------------

    function openSession(): void {
        const remembered = Shapes.storedSession(store.text(), cwd);
        if (remembered !== "")
            resumeSession(remembered, "");
        else
            createSession("", "");
    }

    function beginOpen(): void {
        if (link === "live")
            state = "connecting";
        link = "opening";
        openBuffer = [];
    }

    function resumeSession(id: string, notice: string): void {
        const gen = ++generation;
        beginOpen();
        channel.request("session.resume", { session_id: id, cols: 100, source: Shapes.SOURCE }, (err, res) => {
            if (gen !== root.generation)
                return;
            if (err && Rpc.isSessionNotFound(err)) {
                // The remembered session is gone: start over rather than fail.
                root.store.setText(Shapes.forgetSession(root.store.text(), root.cwd));
                root.createSession("", "the previous session is gone; started a new one");
            } else if (err) {
                root.openFailed(err);
            } else {
                root.adopt(res, notice);
            }
        });
    }

    function createSession(title: string, notice: string): void {
        const gen = ++generation;
        beginOpen();
        const params = { cols: 100, cwd: cwd, source: Shapes.SOURCE };
        if (title !== "")
            params.title = title;
        channel.request("session.create", params, (err, res) => {
            if (gen !== root.generation)
                return;
            if (err)
                root.openFailed(err);
            else
                root.adopt(res, notice);
        });
    }

    // The session could not be opened. With another one still live that stays
    // in use; otherwise this gateway is no use.
    function openFailed(err: var): void {
        if (runtimeId !== "") {
            link = "live";
            state = transcript.turnActive ? "working" : "ready";
            reportError("could not open the session", err);
        } else {
            fail("could not open the session: " + err.message, Rpc.isOutOfSync(err));
        }
    }

    function adopt(res: var, notice: string): void {
        const previous = runtimeId;
        const id = res !== null && typeof res === "object" && typeof res.session_id === "string" ? res.session_id : "";
        const durable = Shapes.durableId(res);
        if (id === "" || durable === "") {
            openFailed(Rpc.makeError(-1, "the gateway returned no session id"));
            return;
        }
        runtimeId = id;
        sessionId = durable;
        sessionTitle = "";
        store.setText(Shapes.rememberSession(store.text(), cwd, durable));
        clearRequests();
        applyOps(transcript.reset(Translate.historyRows(res.messages)));
        link = "live";
        failing = false;
        errorText = "";
        const running = res.running === true;
        if (running)
            transcript.beginTurn();
        state = running ? "working" : "ready";
        stable.restart();
        if (pendingNotice !== "") {
            addNotice(pendingNotice, "");
            pendingNotice = "";
        }
        if (notice !== "")
            addNotice(notice, "");
        applyInfo(res.info);
        const buffered = openBuffer;
        openBuffer = [];
        for (const ev of buffered) {
            if (ev.sessionId === runtimeId)
                dispatchEvent(ev);
        }
        if (previous !== "" && previous !== runtimeId)
            channel.request("session.close", { session_id: previous }, null);
        refreshModels();
        refreshSkills();
        refreshUsage();
        refreshSessions();
    }

    function refreshModels(): void {
        const gen = generation;
        channel.request("model.options", { session_id: runtimeId }, (err, res) => {
            if (gen !== root.generation)
                return;
            if (err) {
                root.log("model.options failed: " + err.message);
                return;
            }
            const catalog = Shapes.modelCatalog(res, { models: root.models, lookup: root.modelLookup });
            root.modelLookup = catalog.lookup;
            root.models = catalog.models;
            if (catalog.current !== "")
                root.modelId = catalog.current;
        });
    }

    function refreshUsage(): void {
        const gen = generation;
        channel.request("session.usage", { session_id: runtimeId }, (err, res) => {
            if (gen !== root.generation || err)
                return;
            root.takeUsage(res);
        });
    }

    function takeUsage(raw: var): void {
        const next = Shapes.usageFrom(raw);
        if (next !== null)
            usage = next;
    }

    // A session snapshot: either the answer of create/resume (a lazy skeleton) or
    // the full one that follows as an event.
    function applyInfo(info: var): void {
        if (info === null || typeof info !== "object")
            return;
        if (typeof info.provider === "string" && info.provider !== "" && typeof info.model === "string" && info.model !== "")
            modelId = info.provider + ":" + info.model;
        if (typeof info.title === "string")
            sessionTitle = info.title;
        takeUsage(info.usage);
        if (!versionChecked && info.version !== undefined) {
            versionChecked = true;
            const notice = Shapes.versionNotice(info);
            if (notice !== "")
                addNotice(notice, "version");
        }
    }

    // ---- turns ---------------------------------------------------------------------------

    // `draft` is what the user typed: handed back to the composer if the
    // gateway turns the prompt down.
    function submit(message: string, shown: string, draft: string): void {
        const at = transcript.rows.length;
        applyOps(transcript.user(shown));
        const startedTurn = !transcript.turnActive;
        if (startedTurn)
            transcript.beginTurn();
        state = "working";
        const gen = generation;
        channel.request("prompt.submit", { session_id: runtimeId, text: message }, err => {
            if (gen !== root.generation || !err)
                return;
            // Turned down: the row for it goes, the text goes back to the composer.
            root.applyOps(root.transcript.retractUser(at, shown));
            if (startedTurn && root.link === "live") {
                root.transcript.turnActive = false;
                root.state = "ready";
            }
            root.rejectSend(draft, "could not send", err);
        });
    }

    // A send that did not go through: say why in the transcript and give the
    // text back so the draft is not lost.
    function rejectSend(draft: string, what: string, err: var): void {
        if (!wanted)
            return;
        if (Rpc.isOutOfSync(err))
            fail(err.message, true);
        addNotice(what + ": " + err.message, "error");
        composerTextOffered(draft);
    }

    function dispatchEvent(ev: var): void {
        const out = transcript.handle(ev);
        applyOps(out.ops);
        for (let i = 0; i < out.effects.length; ++i)
            applyEffect(out.effects[i]);
    }

    function applyEffect(fx: var): void {
        switch (fx.type) {
        case "turnStarted":
            if (link === "live")
                state = "working";
            break;
        case "turnFinished":
            if (link === "live")
                state = "ready";
            turnFinished(fx.outcome);
            break;
        case "usage":
            takeUsage(fx.usage);
            break;
        case "info":
            applyInfo(fx.info);
            break;
        case "title":
            if (fx.sessionId === "" || fx.sessionId === sessionId)
                sessionTitle = fx.title;
            break;
        case "requestCancelled":
            dropServed(fx.id);
            break;
        case "approvalCancelled":
            for (const key in served) {
                if (served[key].kind === "approval" && fx.ids.indexOf(served[key].queueId) >= 0)
                    dropServed(key);
            }
            break;
        case "reclaimed":
            // The gateway let go of the session behind our back: take it up again.
            runtimeId = "";
            resumeSession(sessionId, "the session was released by the gateway; resumed it");
            break;
        }
    }

    // ---- slash commands ----------------------------------------------------------------------

    function runSlash(text: string, depth: int, draft: string): void {
        const parsed = Slash.parseSlash(text);
        const gen = generation;
        if (parsed.name === "new" || parsed.name === "clear") {
            createSession(parsed.name === "new" ? parsed.arg : "", "");
            return;
        }
        if (parsed.name === "title") {
            runTitle(parsed.arg);
            return;
        }
        if (parsed.name === "model" && parsed.arg !== "") {
            const value = Slash.sessionModelArg(parsed.arg);
            if (value !== "")
                switchModel(value, "", false);
            return;
        }
        channel.request("slash.exec", { session_id: runtimeId, command: text.replace(/^\//, "") }, (err, res) => {
            if (gen !== root.generation)
                return;
            if (err) {
                if (Slash.shouldFallbackToDispatch(err))
                    root.dispatchSlash(parsed, depth, draft);
                else
                    root.rejectSend(draft, "/" + parsed.name, err);
                return;
            }
            const directive = Slash.parseDirective(res);
            if (directive !== null)
                root.runDirective(directive, parsed, depth, draft);
            else
                root.addNotice(Slash.outputText(res), "/" + parsed.name);
        });
    }

    function dispatchSlash(parsed: var, depth: int, draft: string): void {
        const gen = generation;
        channel.request("command.dispatch", { session_id: runtimeId, name: parsed.name, arg: parsed.arg }, (err, res) => {
            if (gen !== root.generation)
                return;
            if (err) {
                root.rejectSend(draft, "/" + parsed.name, err);
                return;
            }
            const directive = Slash.parseDirective(res);
            if (directive === null)
                root.rejectSend(draft, "/" + parsed.name, Rpc.makeError(-1, "the gateway answered with something this panel cannot read"));
            else
                root.runDirective(directive, parsed, depth, draft);
        });
    }

    function runDirective(directive: var, parsed: var, depth: int, draft: string): void {
        const actions = Slash.planDirective(directive, parsed.name, parsed.arg, draft);
        for (let i = 0; i < actions.length; ++i) {
            const action = actions[i];
            switch (action.type) {
            case "show":
                addNotice(action.text, "/" + parsed.name);
                break;
            case "submit":
                submit(action.message, action.shown, draft);
                break;
            case "alias":
                if (depth < 4)
                    runSlash(action.text, depth + 1, draft);
                else
                    addNotice("/" + parsed.name + ": too many aliases in a row", "error");
                break;
            case "prefill":
                composerTextOffered(action.text);
                break;
            }
        }
    }

    function runTitle(title: string): void {
        const gen = generation;
        const params = title !== "" ? { session_id: runtimeId, title: title } : { session_id: runtimeId };
        channel.request("session.title", params, (err, res) => {
            if (gen !== root.generation)
                return;
            if (err) {
                root.reportError("/title", err);
                return;
            }
            const now = typeof res.title === "string" ? res.title.trim() : "";
            if (title !== "") {
                root.sessionTitle = now !== "" ? now : title;
                root.addNotice("title set: " + root.sessionTitle + (res.pending === true ? " (applied with the first message)" : ""), "/title");
            } else {
                root.addNotice(now !== "" ? "title: " + now : "this session has no title", "/title");
            }
        });
    }

    // `value` is what the gateway takes for a model switch, already session-scoped.
    // `id` is our model id, or "" when the user typed the model.
    function switchModel(value: string, id: string, confirmed: bool): void {
        const gen = generation;
        channel.request("config.set", { key: "model", session_id: runtimeId, value: value, confirm_expensive_model: confirmed }, (err, res) => {
            if (gen !== root.generation)
                return;
            if (err) {
                root.reportError("model switch", err);
                return;
            }
            if (res.confirm_required === true) {
                // Costly model: ask, and only then repeat with the confirmation.
                const qid = "model-confirm-" + (++root.localCounter);
                root.served[qid] = { kind: "local", resume: () => root.switchModel(value, id, true) };
                root.offerQuestion({
                    id: qid,
                    items: [{
                        id: "confirm",
                        text: res.confirm_message || res.warning || "This model is costly. Switch to it anyway?",
                        choices: ["Switch anyway", "Keep the current model"],
                        multi: false
                    }]
                });
                return;
            }
            const shown = typeof res.value === "string" && res.value !== "" ? res.value : value;
            if (typeof res.warning === "string" && res.warning !== "")
                root.addNotice(res.warning, "model");
            if (res.scope !== undefined && res.scope !== "session")
                root.addNotice("model switched with scope '" + res.scope + "'; it may outlast this session", "model");
            if (res.deferred === true) {
                root.addNotice("model " + shown + " applies from the next turn (this session only)", "model");
            } else {
                if (id !== "")
                    root.modelId = id;
                root.addNotice("model switched to " + shown + " (this session only)", "model");
                root.refreshModels();
            }
        });
    }

    // ---- requests from the gateway ---------------------------------------------------------------

    function onServerRequest(req: var): void {
        const params = req.params;
        const forThisSession = link === "opening" || typeof params.session_id !== "string" || params.session_id === "" || params.session_id === runtimeId;
        const c = Requests.classify(req.id, req.method, params);
        if (!forThisSession && (c.type === "approval" || c.type === "question")) {
            // A session we have let go of: deny, never leave it waiting.
            channel.respond(req.id, c.type === "approval" ? Requests.approvalReply("deny") : {});
            return;
        }
        switch (c.type) {
        case "approval":
            served[req.id] = { kind: "approval", queueId: c.queueId };
            offerApproval(c.request);
            break;
        case "question":
            served[req.id] = { kind: "question", items: c.request.items };
            offerQuestion(c.request);
            break;
        case "decline":
            channel.respond(req.id, c.result);
            if (c.notice !== "")
                addNotice(c.notice, "declined");
            break;
        default:
            channel.respondError(req.id, c.code, c.message);
        }
    }

    function dropServed(id: string): void {
        delete served[id];
        retractRequest(id);
    }

    // Nothing the gateway was waiting on can be answered any more.
    function clearRequests(): void {
        served = ({});
        approvalRequests = [];
        questions = [];
    }

    // ---- gateway process ----------------------------------------------------------------------------

    property GatewayProcess gw: GatewayProcess {
        profile: root.agentId
        cwd: root.cwd
        hermesBin: Config.hermesBin
        onFrame: text => root.channel.feed(text)
        onClosed: code => root.onGatewayClosed(code)
    }

    function onEvent(ev: var): void {
        if (ev.type === "gateway.ready") {
            onFrameReady(ev.payload);
            return;
        }
        // Nothing but the first frame matters before the handshake is done, and
        // events without a session (skin, list changes) have no place in a chat.
        if ((link !== "live" && link !== "opening") || ev.sessionId === "")
            return;
        if (ev.sessionId !== runtimeId) {
            if (link === "opening")
                openBuffer.push(ev);
            return;
        }
        dispatchEvent(ev);
    }

    // Persists which session this agent continues in this directory.
    property FileView store: FileView {
        path: root.stateDir + "/" + Shapes.storeFileName(root.agentId)
        blockLoading: true
        atomicWrites: true
        printErrors: false
        onSaveFailed: error => root.log("could not remember the session: " + error)
    }

    property Timer backoff: Timer {
        onTriggered: {
            if (root.wanted && root.link === "down")
                root.launch();
        }
    }

    // The gateway says ready within a second or two; the TUI waits 15 s.
    property Timer ready: Timer {
        interval: 15000
        onTriggered: root.fail("the gateway did not become ready within " + (interval / 1000) + " s", false)
    }

    // Forgives past failures once a gateway has stayed up a while.
    property Timer stable: Timer {
        interval: 30000
        onTriggered: root.attempt = 0
    }

    // Expires calls nobody answered.
    property Timer sweep: Timer {
        interval: 5000
        running: root.wanted
        repeat: true
        onTriggered: root.channel.sweep()
    }

    property Timer completionTimer: Timer {
        interval: 60
        onTriggered: root.fetchCompletions()
    }

    Component.onCompleted: {
        transcript = new Translate.Transcript();
        channel = new Rpc.Channel({
            send: line => root.gw.send(line),
            onEvent: ev => root.onEvent(ev),
            onRequest: req => root.onServerRequest(req),
            onProblem: text => root.log("protocol: " + text)
        });
    }

    Component.onDestruction: {
        wanted = false;
        gw.stop();
    }
}
