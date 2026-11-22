// Requests the gateway sends to the client, sorted into what the adapter does.
//
// The set is open: a newer Hermes can add methods. Every request gets an
// answer, so `classify` has no "ignore" outcome: it either describes something
// for the user (approval, question), or declines it, or refuses it.
//
//   { type: "approval", request, queueId }          offer through the approvals policy
//   { type: "question", request }                   ask the user
//   { type: "decline",  result, notice }            a secret, sudo or vault value: not asked
//   { type: "refuse",   code, message }             not something this client can serve

const SECRET_METHODS = {
    "sudo": "a sudo password",
    "secret": "a secret value",
    "vault.unlock_prompt": "a password-manager master password",
    "vault.save_login": "a site login to save",
    "vault.code": "a one-time code",
    "display.install.sudo": "a sudo password"
};

// Owned by a desktop window this panel does not have.
const WINDOW_METHODS = ["preview.act", "preview.read", "terminal.read", "window.read", "tour"];

const CHOICES = {
    once: { label: "Allow once", kind: "allow_once" },
    session: { label: "Allow for session", kind: "allow_session" },
    always: { label: "Always allow", kind: "allow_always" },
    deny: { label: "Deny", kind: "deny" }
};

// Gateway error code a client answers when no window of its shows the session.
export const NOT_SHOWN = 4404;

function str(value) {
    return typeof value === "string" ? value : "";
}

function approvalChoices(raw) {
    const offered = Array.isArray(raw) ? raw.filter(c => typeof c === "string" && CHOICES[c] !== undefined) : [];
    if (offered.indexOf("deny") < 0)
        offered.push("deny");
    return offered.map(id => ({ id: id, label: CHOICES[id].label, kind: CHOICES[id].kind }));
}

// `id` is the id of the gateway's request: the answer is a reply frame with it.
export function classify(id, method, params) {
    const p = params !== null && typeof params === "object" ? params : {};
    if (method === "approval") {
        const description = str(p.description).trim();
        return {
            type: "approval",
            queueId: str(p.request_id),
            request: {
                id: id,
                title: description !== "" ? description : (str(p.tool_name) !== "" ? "run " + p.tool_name : "run a command"),
                detail: str(p.command),
                choices: approvalChoices(p.choices)
            }
        };
    }
    if (method === "clarify") {
        const items = [];
        for (const q of Array.isArray(p.questions) ? p.questions : []) {
            if (q === null || typeof q !== "object" || str(q.qid) === "" || str(q.question).trim() === "")
                continue;
            items.push({
                id: q.qid,
                text: q.question.trim(),
                choices: Array.isArray(q.choices) ? q.choices.filter(c => typeof c === "string") : [],
                multi: q.multi_select === true
            });
        }
        // Nothing to ask: an empty answer cancels it.
        if (items.length === 0)
            return { type: "decline", result: {}, notice: "" };
        return { type: "question", request: { id: id, items: items } };
    }
    if (SECRET_METHODS[method] !== undefined) {
        const what = SECRET_METHODS[method] + (str(p.env_var) !== "" ? " (" + p.env_var + ")" : "");
        return {
            type: "decline",
            // An empty value is the protocol's "skipped".
            result: { value: "" },
            notice: "the agent asked for " + what + "; the panel does not take secrets, so it was declined"
        };
    }
    if (WINDOW_METHODS.indexOf(method) >= 0)
        return { type: "refuse", code: NOT_SHOWN, message: "no window of this client shows the session" };
    return { type: "refuse", code: -32601, message: "no handler for server request: " + method };
}

// The reply to an approval: the choice id is the gateway's own.
export function approvalReply(choiceId) {
    return { choice: choiceId };
}

// The reply to a clarification. `answers` maps question item id to a string, or
// to an array of strings for a multiple-choice question (the gateway takes
// those as a JSON array in a string). Empty answers are skipped questions.
export function questionReply(items, answers) {
    const out = {};
    for (const item of items) {
        const given = answers !== null && typeof answers === "object" ? answers[item.id] : undefined;
        let value = null;
        if (Array.isArray(given)) {
            const picked = given.map(String).filter(s => s !== "");
            value = picked.length > 0 ? JSON.stringify(picked) : null;
        } else if (typeof given === "string" && given.trim() !== "") {
            value = item.multi ? JSON.stringify([given]) : given;
        }
        out[item.id] = value;
    }
    return { answers: out };
}
