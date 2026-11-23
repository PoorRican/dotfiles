pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import qs
import qs.deco
import qs.agent

// One agent, from the top: the status block (the recessed plane: MODEL and MODE, which open
// their pickers, CONTEXT as a gauge, the working directory, and a STATE row for what the
// tab's mark cannot say), the session controls (title, NEW, SESSIONS, SKILLS), the
// transcript with the skyscraper drawing behind it, the requests the agent is waiting on, and
// the composer with its send and stop buttons. Renders an AgentSession owned by the Agents
// singleton (it keeps running while the panel is hidden); this tab holds only
// view state and knows nothing of how the agent is reached.
//
// Keys (while this tab is current): Enter sends, Shift+Enter inserts a newline,
// Ctrl+N starts a new session, Ctrl+O opens the session picker, Ctrl+P the
// mode picker, Ctrl+L the model picker, Ctrl+K the skill picker. The composer
// asks the session for completions as it changes; while a list is up Up/Down
// move, Tab completes and goes on to the next stage, Enter completes and closes
// the list (a list item is always highlighted, so Enter sends only when no list
// is up), Esc dismisses the list.
// Ctrl+D opens the directory picker (the folder row of the status block does too): the
// directories the agents already use, the home directory and the wiki, and, once a path is
// typed, the directories under it. Picking one writes it into the agent's profile in
// Settings.agentProfiles, the way the settings' agents page does, and agent/Agents.qml
// restarts that one agent there. It is off while the agent works or connects.
// Pickers: Up/Down/PageUp/PageDown/Home/End move, typing filters, Enter picks,
// Esc closes.
// Approval and question cards sit above the composer. Tab in the composer
// moves into them (Shift+Tab to the last), Tab past either end of a card moves
// on, Esc returns to the composer. Keys of the cards are listed in
// ApprovalCard.qml and QuestionCard.qml.
Item {
    id: root

    // Tab contract.
    property bool active: false

    // Where a request is waiting and the composer is empty, the keyboard goes
    // to its card: opening the panel is how the user answers it.
    function focusInput(): void {
        if (composer.text === "" && approvalUp)
            approvalCard.takeFocus(false);
        else if (composer.text === "" && questionUp && !questionCard.wantsText)
            questionCard.takeFocus(false);
        else
            composer.forceActiveFocus();
    }

    property AgentSession session: null

    // `state` would shadow Item.state.
    readonly property string agentState: session ? session.state : "stopped"
    readonly property bool working: agentState === "working"
    // The agent queues prompts sent mid-turn, so the composer is live while
    // working. Other states (connecting also covers a session switch) are not.
    readonly property bool canSend: agentState === "ready" || agentState === "working"

    // "" (closed), "sessions", "modes", "models", "skills" or "directories".
    property string pickerKind: ""
    readonly property bool pickerOpen: pickerKind !== ""

    // Skills arrive after refreshSkills(); until they do (or skillsWait runs
    // out: an empty answer may not change `skills`), an empty list means
    // "loading", not "none".
    property bool skillsPending: false

    // Follow the newest row unless the user scrolled up.
    property bool stick: true

    // ---- requests waiting for the user ----------------------------------------

    readonly property var approvalList: session ? session.approvalRequests : []
    readonly property var questionList: session ? session.questions : []
    readonly property bool approvalUp: approvalList.length > 0
    readonly property bool questionUp: questionList.length > 0
    readonly property bool cardUp: approvalUp || questionUp

    // The cards on screen, top to bottom: the Tab ring after the composer.
    function visibleCards(): var {
        const cards = [];
        if (approvalUp)
            cards.push(approvalCard);
        if (questionUp)
            cards.push(questionCard);
        return cards;
    }

    // Tab off the end of a card: the next card, or back to the composer.
    function stepCard(from: Item, step: int): void {
        const cards = visibleCards();
        const at = cards.indexOf(from) + step;
        if (at >= 0 && at < cards.length)
            cards[at].takeFocus(step < 0);
        else
            composer.forceActiveFocus();
    }

    // Tab in the composer: into the first card (the last with Shift).
    function enterCards(fromEnd: bool): void {
        const cards = visibleCards();
        if (cards.length > 0)
            cards[fromEnd ? cards.length - 1 : 0].takeFocus(fromEnd);
    }

    // A card that held the keyboard and has no further request hands it to the
    // other card, else back to the composer. While more requests wait behind
    // the answered one the card stays up and keeps the keyboard.
    function afterAnswer(card: Item, hadFocus: bool): void {
        if (hadFocus && visibleCards().indexOf(card) < 0)
            stepCard(card, 1);
    }

    // ---- composer ------------------------------------------------------------

    function submit(): void {
        const text = composer.text.trim();
        if (text === "" || !canSend)
            return;
        // A question waiting for typed text takes the composer as its answer.
        if (questionUp && questionCard.acceptText(text)) {
            composer.clear();
            return;
        }
        session.send(text);
        composer.clear();
        stick = true;
        list.positionViewAtEnd();
    }

    function putInComposer(text: string): void {
        const had = composer.text;
        composer.text = had.trim() === "" ? text : had + (had.endsWith("\n") ? "" : "\n") + text;
        composer.cursorPosition = composer.length;
        composer.forceActiveFocus();
    }

    // ---- completion ----------------------------------------------------------

    // The session answers asynchronously; its `query` says which text it
    // answers, and a list for older text is dropped.
    readonly property var completions: session ? session.completions : null
    readonly property var completionItems: {
        const c = completions;
        if (!c || c.query !== composer.text || c.replaceFrom < 0 || c.replaceFrom > composer.text.length)
            return [];
        return c.items || [];
    }

    property bool slashDismissed: false

    readonly property bool slashOpen: canSend && composer.activeFocus && !pickerOpen && !slashDismissed
        && completionItems.length > 0

    // Replace the composer text from the answer's `replaceFrom` with item
    // `index`'s `insert`. Picking an item that leaves the text as it is is
    // still a pick. `dismiss` closes the list for the resulting text, which
    // typing brings back; without it the next stage's list may follow at once.
    function completeSlash(index: int, dismiss: bool): void {
        const item = completionItems[index];
        if (!item)
            return;
        const next = composer.text.substring(0, completions.replaceFrom) + item.insert;
        composer.text = next;
        composer.cursorPosition = composer.length;
        // After the text change, which clears it.
        slashDismissed = dismiss;
    }

    // Composer keys while the completion list is up; true when consumed.
    function slashKey(event): bool {
        switch (event.key) {
        case Qt.Key_Up:
        case Qt.Key_Backtab:
            slashMenu.move(-1);
            return true;
        case Qt.Key_Down:
            slashMenu.move(1);
            return true;
        case Qt.Key_Tab:
            completeSlash(slashMenu.currentIndex, false);
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (event.modifiers & Qt.ShiftModifier)
                return false;
            // An item is always highlighted while the list is up: Enter picks
            // it, and the next Enter, with the list closed, sends.
            completeSlash(slashMenu.currentIndex, true);
            return true;
        case Qt.Key_Escape:
            slashDismissed = true;
            return true;
        default:
            return false;
        }
    }

    // ---- pickers -------------------------------------------------------------

    function openPicker(kind: string): void {
        if (!session || (kind === "modes" && !hasModes) || (kind === "directories" && !canChangeDir))
            return;
        if (kind === "sessions") {
            session.refreshSessions();
        } else if (kind === "skills") {
            skillsPending = true;
            skillsWait.restart();
            session.refreshSkills();
        }
        pickerKind = kind;
        choice.open();
    }

    function closePicker(): void {
        pickerKind = "";
        composer.forceActiveFocus();
    }

    function togglePicker(kind: string): void {
        if (pickerKind === kind)
            closePicker();
        else
            openPicker(kind);
    }

    // A skill is a slash command: its invocation `/name ` goes to the start of
    // the draft, replacing a leading slash word and keeping the rest. Nothing
    // is sent; the user adds arguments and sends.
    function insertSkill(name: string): void {
        const had = composer.text;
        const rest = (had.startsWith("/") ? had.replace(/^\/\S*/, "") : had).replace(/^\s+/, "");
        composer.text = "/" + name + " " + rest;
        composer.cursorPosition = composer.length;
    }

    function choose(item): void {
        const kind = pickerKind;
        closePicker();
        switch (kind) {
        case "sessions":
            session.loadSession(item.id);
            break;
        case "modes":
            if (!item.current)
                session.setMode(item.id);
            break;
        case "models":
            if (!item.current)
                session.setModel(item.id);
            break;
        case "skills":
            insertSkill(item.id);
            break;
        case "directories":
            changeDirectory(item.id);
            break;
        }
    }

    // The agent restarts in `path`: its profile gets the new directory, as the settings' agents
    // page writes it (the whole list, every other field as it was), and agent/Agents.qml brings
    // the running session in line.
    function changeDirectory(path: string): void {
        if (!session || path === session.cwd)
            return;
        const id = session.agentId;
        Settings.set("agentProfiles", Config.profiles.map(p => ({
            id: p.id, label: p.label, cwd: p.id === id ? path : p.cwd, approvals: p.approvals, adapter: p.adapter
        })));
    }

    function stamp(value): string {
        if (value === undefined || value === null || value === "")
            return "";
        let ms = typeof value === "number" ? (value < 1e12 ? value * 1000 : value) : Date.parse(value);
        if (isNaN(ms))
            return String(value).substring(0, 16);
        return Qt.formatDateTime(new Date(ms), "MM-dd HH:mm");
    }

    // The open picker's rows: { id, name, detail, current }.
    readonly property var pickerItems: {
        if (!session)
            return [];
        switch (pickerKind) {
        case "sessions":
            return (session.sessions || []).map(s => ({
                id: s.id,
                name: s.title && s.title !== "" ? s.title : "(untitled)",
                detail: s.detail && s.detail !== "" ? s.detail : stamp(s.updatedAt),
                current: s.id === session.sessionId
            }));
        case "modes":
            return (session.modes || []).map(m => ({
                id: m.id, name: m.name, detail: m.description, current: m.id === session.modeId
            }));
        case "models":
            return (session.models || []).map(m => ({
                id: m.id, name: m.name, detail: m.description, current: m.id === session.modelId
            }));
        case "skills":
            return (session.skills || []).map(k => ({
                id: k.name, name: k.name, detail: k.description, current: false
            }));
        case "directories":
            return directoryItems;
        default:
            return [];
        }
    }

    readonly property var pickerSpec: ({
        "sessions": {
            title: "SESSIONS",
            hint: "Ctrl+O  \u00b7  Enter loads  \u00b7  type to filter  \u00b7  Esc closes",
            empty: "no earlier sessions"
        },
        "modes": {
            title: "MODE",
            hint: "Ctrl+P  \u00b7  Enter selects  \u00b7  Esc closes",
            empty: ""
        },
        "models": {
            title: "MODEL",
            hint: "Ctrl+L  \u00b7  Enter selects  \u00b7  type to filter  \u00b7  Esc closes",
            empty: "the agent offers no models"
        },
        "directories": {
            title: "DIRECTORY",
            hint: "Ctrl+D  \u00b7  Enter restarts this agent there  \u00b7  type a path to browse, Tab goes into it  \u00b7  Esc closes",
            empty: "no directory under that path"
        },
        "skills": {
            title: "SKILLS",
            hint: "Ctrl+K  \u00b7  type to filter  \u00b7  Enter puts /<name> in the composer (nothing is sent)",
            empty: root.skillsPending ? "loading skills\u2026" : "no skills for this profile"
        }
    })

    // ---- directories ---------------------------------------------------------

    // The agent may change directory when that does not cut a turn short: a restart stops it.
    readonly property bool canChangeDir: !!session && (agentState === "ready" || agentState === "stopped" || agentState === "error")

    // What is typed in the open directory picker.
    readonly property string typedPath: pickerKind === "directories" ? choice.filter : ""

    function expandHome(path: string): string {
        return path === "~" || path.startsWith("~/") ? home + path.substring(1) : path;
    }

    function showHome(path: string): string {
        return home !== "" && (path === home || path.startsWith(home + "/")) ? "~" + path.substring(home.length) : path;
    }

    // A path as the user typed them: absolute when they began with "/", otherwise with ~.
    function shownPath(path: string): string {
        return typedPath.startsWith("/") ? path : showHome(path);
    }

    // The directory whose children the typed path points into: the typed one when it ends in a
    // "/", else the one above it. "" while nothing path-like is typed.
    readonly property string browseDir: {
        const t = typedPath;
        if (t === "~")
            return home;
        if (!t.startsWith("/") && !t.startsWith("~/"))
            return "";
        const abs = expandHome(t);
        if (abs.endsWith("/"))
            return abs.length > 1 ? abs.replace(/\/+$/, "") : "/";
        const i = abs.lastIndexOf("/");
        return i <= 0 ? "/" : abs.substring(0, i);
    }

    // The directory names under browseDir.
    property var browsed: []

    function refreshBrowsed(): void {
        if (folders.status !== FolderListModel.Ready || browseDir === "") {
            browsed = [];
            return;
        }
        const names = [];
        for (let i = 0; i < folders.count && i < 400; ++i)
            names.push(folders.get(i, "fileName"));
        browsed = names;
    }

    FolderListModel {
        id: folders

        folder: root.browseDir === "" ? "file:///" : "file://" + root.browseDir.split("/").map(encodeURIComponent).join("/")
        showFiles: false
        showDirs: true
        showDotAndDotDot: false
        showHidden: root.typedPath.substring(root.typedPath.lastIndexOf("/") + 1).startsWith(".")
        sortField: FolderListModel.Name

        onStatusChanged: root.refreshBrowsed()
        onCountChanged: root.refreshBrowsed()
    }

    onBrowseDirChanged: refreshBrowsed()

    // The rows of the directory picker: the agent's own directory, those of the other agents, the
    // home directory and the wiki, then what lies under the typed path.
    readonly property var directoryItems: {
        const rows = [];
        const seen = {};
        const add = (path, why) => {
            if (path === "" || seen[path] === true)
                return;
            seen[path] = true;
            rows.push({ id: path, name: shownPath(path), detail: why, current: !!session && path === session.cwd });
        };
        if (session)
            add(session.cwd, "this agent");
        for (const p of Config.profiles) {
            if (!session || p.id !== session.agentId)
                add(p.cwd, p.label);
        }
        add(home, "home");
        add(Config.wikiDir.replace(/\/+$/, ""), "wiki");
        for (const name of browsed)
            add((browseDir === "/" ? "" : browseDir) + "/" + name, "");
        return rows;
    }

    // ---- status area ---------------------------------------------------------

    function nameOf(list, id: string): string {
        for (const entry of list || []) {
            if (entry.id === id)
                return entry.name;
        }
        return id;
    }

    // 42300 -> "42.3k", 200000 -> "200k", 1000000 -> "1M".
    function kilo(n): string {
        if (n >= 1e6)
            return Math.round(n / 1e5) / 10 + "M";
        if (n >= 1e3)
            return Math.round(n / 1e2) / 10 + "k";
        return String(Math.round(n));
    }

    readonly property bool hasModes: !!session && (session.modes || []).length > 0
    readonly property bool hasModels: !!session && (session.models || []).length > 0

    readonly property var usage: session ? session.usage : null
    readonly property real usageFraction: usage && usage.size > 0 ? usage.used / usage.size : 0
    readonly property string usageCounts: usage && usage.size > 0 ? kilo(usage.used) + " of " + kilo(usage.size) : (usage ? kilo(usage.used) : "")

    // The state the status block names in words: the ones the tab's mark cannot say.
    readonly property bool stateShown: agentState === "connecting" || agentState === "error" || agentState === "stopped"
    readonly property string statusText: {
        switch (agentState) {
        case "connecting": return "Connecting\u2026";
        case "error": return session && session.errorText !== "" ? session.errorText : "Unknown error";
        default: return "Stopped";
        }
    }

    // The working directory, with the home directory as ~ and the last name set apart.
    readonly property string home: Quickshell.env("HOME") || ""
    readonly property string cwdShort: {
        const c = session ? session.cwd : "";
        return home !== "" && (c === home || c.indexOf(home + "/") === 0) ? "~" + c.substring(home.length) : c;
    }
    readonly property int cwdSlash: cwdShort.lastIndexOf("/")

    // The skyscraper behind the transcript: faint, and gone once the text reaches it.
    readonly property real skyOpacity: {
        const filled = Math.min(list.contentHeight, list.height);
        const reach = filled - (sky.y - 24);
        return Math.max(0, Math.min(1, 1 - reach / 96));
    }

    // Room above a transcript row: a run of tool calls sits close together.
    function gapAbove(index: int, kind: string): int {
        if (index <= 0 || !session)
            return 0;
        const before = session.messages.get(index - 1).kind;
        if (kind === "tool" && before === "tool")
            return 10;
        if (kind === "notice" || before === "notice")
            return 22;
        return 32;
    }

    // The last row is a tool call that is still running: it carries its own working mark.
    property bool toolRunning: false

    function refreshTail(): void {
        const rows = session ? session.messages : null;
        const last = rows && rows.count > 0 ? rows.get(rows.count - 1) : null;
        toolRunning = last !== null && last.kind === "tool" && last.status === "in_progress";
    }

    onSessionChanged: refreshTail()

    Connections {
        target: root.session ? root.session.messages : null

        function onDataChanged(): void {
            root.refreshTail();
        }

        function onRowsInserted(): void {
            root.refreshTail();
        }

        function onRowsRemoved(): void {
            root.refreshTail();
        }

        function onModelReset(): void {
            root.refreshTail();
        }
    }

    readonly property bool showWorking: working && !toolRunning

    onActiveChanged: {
        if (active) {
            stick = true;
            Qt.callLater(() => list.positionViewAtEnd());
        } else {
            pickerKind = "";
        }
    }

    // A card that held the keyboard and was withdrawn by the agent (not answered here, which hands
    // the keyboard on in afterAnswer) leaves it nowhere: the composer takes it.
    onCardUpChanged: {
        if (!cardUp && active && !pickerOpen)
            composer.forceActiveFocus();
    }

    // A picker for modes cannot stay open once the agent has none.
    onHasModesChanged: {
        if (!hasModes && pickerKind === "modes")
            closePicker();
    }

    Connections {
        target: root.session

        function onSkillsChanged(): void {
            root.skillsPending = false;
        }

        // The agent offers text instead of sending it: it lands in the composer.
        function onComposerTextOffered(text: string): void {
            root.putInComposer(text);
        }
    }

    Timer {
        id: skillsWait

        interval: 3000
        onTriggered: root.skillsPending = false
    }

    Connections {
        target: composer

        function onTextChanged(): void {
            // Typing after an Esc brings the list back.
            root.slashDismissed = false;
            if (root.session && root.canSend && composer.text !== "")
                root.session.requestCompletions(composer.text);
        }
    }

    Shortcut {
        sequence: "Ctrl+N"
        enabled: root.active && !!root.session
        onActivated: root.session.newSession()
    }

    Shortcut {
        sequence: "Ctrl+O"
        enabled: root.active && !!root.session
        onActivated: root.togglePicker("sessions")
    }

    Shortcut {
        sequence: "Ctrl+P"
        enabled: root.active && root.hasModes && root.canSend
        onActivated: root.togglePicker("modes")
    }

    Shortcut {
        sequence: "Ctrl+L"
        enabled: root.active && !!root.session && root.canSend
        onActivated: root.togglePicker("models")
    }

    Shortcut {
        sequence: "Ctrl+D"
        enabled: root.active && root.canChangeDir
        onActivated: root.togglePicker("directories")
    }

    Shortcut {
        sequence: "Ctrl+K"
        enabled: root.active && !!root.session && root.canSend
        onActivated: root.togglePicker("skills")
    }

    ColumnLayout {
        id: column

        anchors.fill: parent
        anchors.leftMargin: 26
        anchors.rightMargin: 26
        anchors.topMargin: 25
        anchors.bottomMargin: 28
        spacing: 0

        // The status block: the recessed plane of the mockups. MODEL (and MODE) open their
        // pickers; CONTEXT is the gauge and its percentage; the folder is the working directory.
        // A state the tab's mark cannot say (connecting, error, stopped) takes a row of its own.
        Card {
            id: status

            Layout.fillWidth: true
            Layout.preferredHeight: statusColumn.implicitHeight + 32

            ColumnLayout {
                id: statusColumn

                x: 22
                y: 16
                width: status.width - 44
                spacing: 4

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(26, stateText.implicitHeight + 6)
                    visible: root.stateShown

                    RoleText {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "label"
                        color: Theme.mutedT
                        text: "state"
                    }

                    DiamondMark {
                        x: 104
                        anchors.verticalCenter: parent.verticalCenter
                        kind: root.agentState === "error" ? "solid" : "hollow"
                        color: root.agentState === "error" ? Theme.urgent : Theme.mutedT
                    }

                    RoleText {
                        id: stateText

                        x: 104 + 22
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x
                        role: "value"
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        color: root.agentState === "error" ? Theme.urgT : Theme.fg2
                        text: root.statusText
                    }
                }

                StatusChip {
                    Layout.fillWidth: true
                    visible: root.hasModels
                    enabled: root.canSend
                    toggled: root.pickerKind === "models"
                    label: "model"
                    value: root.session ? root.nameOf(root.session.models, root.session.modelId) : ""
                    onClicked: root.togglePicker("models")
                }

                StatusChip {
                    Layout.fillWidth: true
                    visible: root.hasModes
                    enabled: root.canSend
                    toggled: root.pickerKind === "modes"
                    label: "mode"
                    value: root.session ? root.nameOf(root.session.modes, root.session.modeId) : ""
                    onClicked: root.togglePicker("modes")
                }

                // Context window use; absent until the agent reports it.
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    visible: root.usage !== null && root.usage !== undefined

                    RoleText {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "label"
                        color: Theme.mutedT
                        text: "context"
                    }

                    RoleText {
                        id: percent

                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        role: "value"
                        color: root.usageFraction >= 0.9 ? Theme.urgT : Theme.accT
                        text: Math.round(root.usageFraction * 100) + "%"
                    }

                    RoleText {
                        id: counts

                        anchors.right: percent.left
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        visible: parent.width > 380
                        role: "note"
                        color: Theme.mutedT
                        text: root.usageCounts
                    }

                    Gauge {
                        x: 104
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(40, Math.min(190, (counts.visible ? counts.x : percent.x) - 14 - 104))
                        value: root.usageFraction
                        tone: root.usageFraction >= 0.9 ? Theme.urgent : Theme.accent
                        solid: root.usageFraction >= 0.75
                    }
                }

                // The working directory: the folder row opens the directory picker.
                StatusChip {
                    Layout.fillWidth: true
                    visible: root.cwdShort !== ""
                    enabled: root.canChangeDir
                    toggled: root.pickerKind === "directories"
                    glyph: "\uf07b"
                    role: "code"
                    elideMode: Text.ElideLeft
                    value: root.cwdShort.substring(0, root.cwdSlash + 1)
                    tail: root.cwdShort.substring(root.cwdSlash + 1)
                    onClicked: root.togglePicker("directories")
                }
            }
        }

        // Session controls: the session's title, and the buttons that start a new one or open a picker.
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 14
            Layout.preferredHeight: 28
            spacing: 8

            RoleText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                role: "value"
                elide: Text.ElideRight
                color: Theme.fg2
                text: root.session && root.session.sessionTitle !== "" ? root.session.sessionTitle : "(untitled)"
            }

            Button {
                visible: root.agentState === "stopped"
                label: "start"
                enabled: !!root.session
                onClicked: root.session.start()
            }

            Button {
                kind: "ghost"
                label: "new"
                enabled: !!root.session && root.agentState !== "connecting"
                onClicked: {
                    root.closePicker();
                    root.session.newSession();
                }
            }

            Button {
                kind: "ghost"
                label: "sessions"
                toggled: root.pickerKind === "sessions"
                enabled: !!root.session
                onClicked: root.togglePicker("sessions")
            }

            Button {
                kind: "ghost"
                label: "skills"
                toggled: root.pickerKind === "skills"
                enabled: !!root.session && root.canSend
                onClicked: root.togglePicker("skills")
            }
        }

        // Transcript, with the skyscraper behind it, the completion list above the composer and
        // the pickers over the top.
        Item {
            id: view

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 20
            clip: true

            Skyscraper {
                id: sky

                drawScale: 0.84
                x: Math.round((view.width - width) / 2)
                y: view.height - height - 22
                opacity: root.skyOpacity

                Behavior on opacity {
                    NumberAnimation { duration: Theme.durBase; easing.type: Theme.easeOut }
                }
            }

            ListView {
                id: list

                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 10
                clip: true
                spacing: 0
                boundsBehavior: Flickable.StopAtBounds
                model: root.session ? root.session.messages : null

                delegate: MessageRow {
                    required property int index
                    required property string text

                    width: list.width
                    body: text
                    agentName: root.session ? root.session.label : ""
                    topGap: root.gapAbove(index, kind)
                    active: root.working && index === list.count - 1
                }

                // The working mark after the last row while the turn runs.
                footer: Item {
                    width: list.width
                    height: root.showWorking ? 50 : 0

                    WorkingMark {
                        x: 26
                        y: 20
                        size: 8
                        running: root.showWorking && root.active
                        visible: root.showWorking
                    }
                }

                onCountChanged: if (root.stick) Qt.callLater(() => positionViewAtEnd())
                onContentHeightChanged: if (root.stick) Qt.callLater(() => positionViewAtEnd())
                onMovementStarted: root.stick = false
                onAtYEndChanged: if (atYEnd) root.stick = true
            }

            ScrollMark {
                flick: list
                x: view.width - 3
                y: 0
                height: view.height
            }

            // Completion list, above the composer.
            SlashMenu {
                id: slashMenu

                visible: root.slashOpen
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Math.min(parent.height, implicitHeight)
                items: root.completionItems
                onPicked: index => {
                    root.completeSlash(index, true);
                    composer.forceActiveFocus();
                }
            }

            // Session, mode, model and skill pickers, over the transcript.
            ChoicePicker {
                id: choice

                visible: root.pickerOpen
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: Math.min(parent.height, implicitHeight)
                items: root.pickerItems
                title: root.pickerOpen ? root.pickerSpec[root.pickerKind].title : ""
                hint: root.pickerOpen ? root.pickerSpec[root.pickerKind].hint : ""
                emptyText: root.pickerOpen ? root.pickerSpec[root.pickerKind].empty : ""
                detailBelow: root.pickerKind !== "models" && root.pickerKind !== "directories"
                completable: root.pickerKind === "directories"

                onPicked: item => root.choose(item)
                onDismissed: root.closePicker()
            }
        }

        // Requests the agent is waiting on, above the composer.
        ApprovalCard {
            id: approvalCard

            Layout.fillWidth: true
            Layout.topMargin: 12
            visible: root.approvalUp
            request: root.approvalUp ? root.approvalList[0] : null
            queued: Math.max(0, root.approvalList.length - 1)
            maxBodyHeight: Math.round(root.height * 0.22)

            onChosen: choiceId => {
                const hadFocus = approvalCard.activeFocus;
                root.session.answerApproval(approvalCard.requestId, choiceId);
                root.afterAnswer(approvalCard, hadFocus);
            }
            onReleased: composer.forceActiveFocus()
            onStepped: step => root.stepCard(approvalCard, step)
        }

        QuestionCard {
            id: questionCard

            Layout.fillWidth: true
            Layout.topMargin: 12
            visible: root.questionUp
            question: root.questionUp ? root.questionList[0] : null
            queued: Math.max(0, root.questionList.length - 1)
            maxBodyHeight: Math.round(root.height * 0.3)

            onSubmitted: answers => {
                const hadFocus = questionCard.activeFocus;
                root.session.answerQuestion(questionCard.questionId, answers);
                root.afterAnswer(questionCard, hadFocus);
            }
            onDismissed: {
                const hadFocus = questionCard.activeFocus;
                root.session.dismissQuestion(questionCard.questionId);
                root.afterAnswer(questionCard, hadFocus);
            }
            onEditRequested: text => root.putInComposer(text)
            onReleased: composer.forceActiveFocus()
            onStepped: step => root.stepCard(questionCard, step)
        }

        // Composer: the recessed field, the hints in capitals, the send button, and while the
        // agent works the stop button beside it.
        Item {
            id: field

            readonly property int sendX: width - 14 - 46

            Layout.fillWidth: true
            Layout.topMargin: 16
            Layout.preferredHeight: Math.min(22 + 8 * 26 + 62, Math.max(112, 22 + composer.contentHeight + 62))

            CutShape {
                anchors.fill: parent
                cut: Theme.cutSmall
                fillColor: Theme.alpha(Theme.ink, 0.70)
                frame: "secondary"
                lineColor: composer.activeFocus ? Theme.accentDim : Theme.edge

                Behavior on lineColor {
                    ColorAnimation { duration: Theme.durFast }
                }
            }

            Flickable {
                id: composerFlick

                x: 24
                y: 22
                width: field.width - 24 - 24
                height: field.height - 22 - 62
                clip: true
                contentWidth: width
                contentHeight: composer.contentHeight
                boundsBehavior: Flickable.StopAtBounds

                function ensureVisible(r: rect): void {
                    if (contentY >= r.y)
                        contentY = r.y;
                    else if (contentY + height <= r.y + r.height)
                        contentY = r.y + r.height - height;
                }

                TextEdit {
                    id: composer

                    width: composerFlick.width
                    wrapMode: TextEdit.Wrap
                    color: Theme.fg
                    selectionColor: Theme.accentDim
                    selectedTextColor: Theme.bg
                    cursorDelegate: Rectangle {
                        width: 2
                        color: Theme.accent
                    }
                    font.family: Theme.roles.body.family
                    font.pixelSize: Theme.roles.body.size
                    font.weight: Theme.roles.body.weight
                    font.letterSpacing: Theme.roles.body.spacing * Theme.roles.body.size
                    renderType: TextEdit.QtRendering
                    selectByMouse: true
                    // Enabled only while the agent can take a prompt; a draft
                    // survives (and stays selectable) while it connects.
                    readOnly: !root.canSend

                    onCursorRectangleChanged: composerFlick.ensureVisible(cursorRectangle)

                    Keys.onPressed: event => {
                        if (root.slashOpen && root.slashKey(event)) {
                            event.accepted = true;
                        } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                && !(event.modifiers & Qt.ShiftModifier)) {
                            root.submit();
                            event.accepted = true;
                        } else if ((event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) && root.cardUp) {
                            root.enterCards(event.key === Qt.Key_Backtab);
                            event.accepted = true;
                        }
                    }

                    RoleText {
                        visible: composer.text.length === 0
                        width: composer.width
                        role: "body"
                        font.italic: true
                        elide: Text.ElideRight
                        color: Theme.fg2
                        text: root.questionUp && questionCard.wantsText ? "Answer: " + questionCard.textPrompt
                            : root.working ? "Queue a follow-up\u2026"
                            : root.canSend ? "Message " + (root.session ? root.session.label : "") + "\u2026"
                            : root.agentState === "connecting" ? "Connecting\u2026"
                            : "Agent not running"
                    }
                }
            }

            // The hints, in capitals.
            RoleText {
                x: 24
                y: field.height - 14 - 23 - Math.round(implicitHeight / 2)
                width: Math.max(0, (stop.visible ? stop.x : send.x) - 12 - x)
                role: "caption"
                elide: Text.ElideRight
                color: Theme.fg2
                visible: root.canSend
                text: root.questionUp && questionCard.wantsText ? "enter answers the question"
                    : root.working ? "enter queues a follow-up  \u00b7  stop interrupts"
                    : "/ commands  \u00b7  enter sends  \u00b7  shift+enter newline"
            }

            // Stop, while the agent works.
            Button {
                id: stop

                x: field.sendX - 8 - 46
                y: field.height - 14 - 46
                width: 46
                height: 46
                visible: root.working
                danger: true
                onClicked: root.session.cancel()

                Icon {
                    anchors.centerIn: parent
                    glyph: "\uf04d"
                    size: 18
                    color: Theme.urgT
                }
            }

            Button {
                id: send

                x: field.sendX
                y: field.height - 14 - 46
                width: 46
                height: 46
                kind: "primary"
                enabled: root.canSend
                onClicked: root.submit()

                Icon {
                    anchors.centerIn: parent
                    glyph: "\uf062"
                    size: 20
                    color: send.enabled ? Theme.bg : Theme.mutedT
                }
            }
        }
    }
}
