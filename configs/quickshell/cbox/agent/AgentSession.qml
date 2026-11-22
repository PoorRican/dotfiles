pragma ComponentBehavior: Bound

import QtQuick

// One conversation with one agent: the only contract the panel GUI codes
// against. It says nothing about how the agent is reached. An adapter (see
// ../hermes) derives from this type, fills the properties and overrides the
// methods; the GUI never imports an adapter and never sees a wire message.
//
// Row and item shapes are fixed here so that both sides agree on them:
//   messages rows   { kind, text, title, status }
//                   kind: user | agent | thought | tool | notice
//   sessions        [{ id, title, detail, updatedAt }]
//   completions     { query, replaceFrom, items: [{ insert, label, description, kind }] }
//                   kind: command | skill | argument. Picking an item replaces the
//                   composer text from index `replaceFrom` to its end with `insert`.
//   skills          [{ name, description }]
//   models, modes   [{ id, name, description }]
//   usage           { used, size } in tokens, or null when unknown
//   approvalRequests [{ id, title, detail, choices: [{ id, label, kind }] }]
//                   kind: allow_once | allow_session | allow_always | deny
//   questions       [{ id, items: [{ id, text, choices: [string], multi }] }]
QtObject {
    id: root

    // ---- identity, set by whoever creates the session ----------------------

    property string agentId: ""
    property string label: ""
    property string cwd: ""
    // "auto" answers a permission request with its allow-once choice. Any other
    // value leaves the request in `approvalRequests` for the user.
    property string approvals: "ask"

    // ---- connection ---------------------------------------------------------

    // stopped | connecting | ready | working | error
    property string state: "stopped"
    property string errorText: ""

    // ---- session ------------------------------------------------------------

    // Durable id: the same conversation keeps it across restarts.
    property string sessionId: ""
    property string sessionTitle: ""
    property var sessions: []

    readonly property ListModel messages: ListModel {}

    // ---- composer assistance ------------------------------------------------

    // Answer to the latest requestCompletions(); `query` is the text it answers,
    // so the GUI can drop a list that arrives after the text moved on.
    property var completions: ({ query: "", replaceFrom: 0, items: [] })
    property var skills: []

    // ---- settings -----------------------------------------------------------

    property var models: []
    property string modelId: ""
    // Empty when the agent has no selectable modes.
    property var modes: []
    property string modeId: ""
    property var usage: null

    // ---- requests waiting for the user --------------------------------------

    property var approvalRequests: []
    property var questions: []

    // complete | error | interrupted
    signal turnFinished(string outcome)
    // The agent offers text for the composer instead of sending it.
    signal composerTextOffered(string text)
    // approval | question: something in the lists above needs the user.
    signal attentionNeeded(string reason)

    // ---- methods adapters override -----------------------------------------

    function start(): void {
        unimplemented("start");
    }

    function stop(): void {
        unimplemented("stop");
    }

    // Plain prompts and slash commands alike; the adapter tells them apart.
    function send(text: string): void {
        unimplemented("send");
    }

    function cancel(): void {
        unimplemented("cancel");
    }

    function newSession(): void {
        unimplemented("newSession");
    }

    function loadSession(id: string): void {
        unimplemented("loadSession");
    }

    function refreshSessions(): void {
        unimplemented("refreshSessions");
    }

    // `text` is the whole composer text. The answer arrives in `completions`.
    function requestCompletions(text: string): void {
        unimplemented("requestCompletions");
    }

    // The answer arrives by reassigning `skills`, also when nothing changed.
    function refreshSkills(): void {
        unimplemented("refreshSkills");
    }

    function setModel(id: string): void {
        unimplemented("setModel");
    }

    function setMode(id: string): void {
        unimplemented("setMode");
    }

    function answerApproval(id: string, choiceId: string): void {
        unimplemented("answerApproval");
    }

    // answers: { <question item id>: string | [string] }
    function answerQuestion(id: string, answers: var): void {
        unimplemented("answerQuestion");
    }

    function dismissQuestion(id: string): void {
        unimplemented("dismissQuestion");
    }

    // ---- helpers for adapters (protocol-neutral policy lives here) ----------

    function unimplemented(name: string): void {
        console.warn("AgentSession." + name + "() is not implemented by this adapter");
    }

    function addRow(kind: string, text: string, title: string, status: string): void {
        messages.append({ kind: kind, text: text, title: title, status: status });
    }

    // Adapters call this when the agent asks permission. Applies the approvals
    // policy: "auto" answers with the allow-once choice and records it in the
    // transcript; otherwise, or when the request has no allow-once choice, the
    // request waits for the user.
    function offerApproval(request: var): void {
        if (approvals === "auto") {
            const choices = request.choices || [];
            for (let i = 0; i < choices.length; ++i) {
                if (choices[i].kind === "allow_once") {
                    answerApproval(request.id, choices[i].id);
                    addRow("notice", "approved once: " + request.title, "approval", "");
                    return;
                }
            }
        }
        approvalRequests = approvalRequests.concat([request]);
        attentionNeeded("approval");
    }

    function offerQuestion(question: var): void {
        questions = questions.concat([question]);
        attentionNeeded("question");
    }

    // Removes an approval or question that was answered or withdrawn.
    function retractRequest(id: string): void {
        approvalRequests = approvalRequests.filter(request => request.id !== id);
        questions = questions.filter(question => question.id !== id);
    }
}
