pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs
import qs.agent

// One agent: transcript, composer, status area, session controls, and the
// requests the agent is waiting on. Renders an AgentSession owned by the Agents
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

    // "" (closed), "sessions", "modes", "models" or "skills".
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
        if (!session || (kind === "modes" && !hasModes))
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
        }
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
        "skills": {
            title: "SKILLS",
            hint: "Ctrl+K  \u00b7  type to filter  \u00b7  Enter puts /<name> in the composer (nothing is sent)",
            empty: root.skillsPending ? "loading skills\u2026" : "no skills for this profile"
        }
    })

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
    readonly property string usageText: {
        if (usage === null || usage === undefined)
            return "";
        const size = usage.size > 0 ? "/" + kilo(usage.size) + " " + Math.round(usageFraction * 100) + "%" : "";
        return "ctx " + kilo(usage.used) + size;
    }

    readonly property string statusText: {
        switch (agentState) {
        case "connecting": return "connecting";
        case "ready": return "ready";
        case "working": return "working";
        case "error": return "error: " + (session && session.errorText !== "" ? session.errorText : "unknown");
        default: return "stopped";
        }
    }

    readonly property color statusColor: agentState === "error" ? Theme.urgent
        : agentState === "working" ? Theme.accent
        : agentState === "ready" ? Theme.accentDim
        : Theme.muted

    onActiveChanged: {
        if (active) {
            stick = true;
            Qt.callLater(() => list.positionViewAtEnd());
        } else {
            pickerKind = "";
        }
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
        sequence: "Ctrl+K"
        enabled: root.active && !!root.session && root.canSend
        onActivated: root.togglePicker("skills")
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.pad
        spacing: Theme.pad

        // Session controls.
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.pad

            PixelButton {
                label: "NEW"
                enabled: !!root.session && root.agentState !== "connecting"
                onClicked: {
                    root.closePicker();
                    root.session.newSession();
                }
            }

            PixelButton {
                label: "SESSIONS"
                toggled: root.pickerKind === "sessions"
                enabled: !!root.session
                onClicked: root.togglePicker("sessions")
            }

            PixelButton {
                label: "SKILLS"
                toggled: root.pickerKind === "skills"
                enabled: !!root.session && root.canSend
                onClicked: root.togglePicker("skills")
            }

            PixelText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                elide: Text.ElideRight
                color: Theme.muted
                text: root.session && root.session.sessionTitle !== "" ? root.session.sessionTitle : "(untitled)"
            }

            PixelButton {
                visible: root.working
                label: "CANCEL"
                danger: true
                onClicked: root.session.cancel()
            }

            PixelButton {
                visible: root.agentState === "stopped"
                label: "START"
                enabled: !!root.session
                onClicked: root.session.start()
            }
        }

        // Status area: agent state and context usage, then mode and model.
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: statusColumn.implicitHeight + Theme.pad
            color: Theme.bgAlt

            Rectangle {
                width: Theme.border
                height: parent.height
                color: root.statusColor
            }

            ColumnLayout {
                id: statusColumn

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Theme.border + Theme.pad
                anchors.rightMargin: Theme.pad
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(Theme.pad / 2)

                Item {
                    Layout.fillWidth: true
                    implicitHeight: Math.max(statusLabel.implicitHeight, usageLabel.implicitHeight)

                    PixelText {
                        id: statusLabel
                        anchors.left: parent.left
                        anchors.right: usageLabel.visible ? usageLabel.left : parent.right
                        anchors.rightMargin: usageLabel.visible ? Theme.pad : 0
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        color: root.statusColor
                        text: root.statusText
                    }

                    // Context window use; absent until the agent reports it.
                    PixelText {
                        id: usageLabel
                        anchors.right: parent.right
                        visible: root.usageText !== ""
                        color: root.usageFraction >= 0.9 ? Theme.urgent
                            : root.usageFraction >= 0.75 ? Theme.accent
                            : Theme.muted
                        text: root.usageText
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    visible: root.hasModes || root.hasModels
                    spacing: Theme.pad

                    StatusChip {
                        id: modeChip
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.maximumWidth: implicitWidth
                        visible: root.hasModes
                        enabled: root.canSend
                        toggled: root.pickerKind === "modes"
                        label: "mode"
                        value: root.session ? root.nameOf(root.session.modes, root.session.modeId) : ""
                        onClicked: root.togglePicker("modes")
                    }

                    StatusChip {
                        id: modelChip
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.maximumWidth: implicitWidth
                        visible: root.hasModels
                        enabled: root.canSend
                        toggled: root.pickerKind === "models"
                        label: "model"
                        value: root.session ? root.nameOf(root.session.models, root.session.modelId) : ""
                        onClicked: root.togglePicker("models")
                    }

                    // Takes the slack so the chips sit left.
                    Item {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                    }
                }
            }
        }

        // Transcript.
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: list

                anchors.fill: parent
                anchors.rightMargin: Theme.pad
                clip: true
                spacing: Theme.pad
                boundsBehavior: Flickable.StopAtBounds
                model: root.session ? root.session.messages : null

                delegate: MessageRow {
                    required property string text

                    width: list.width
                    body: text
                }

                onCountChanged: if (root.stick) Qt.callLater(() => positionViewAtEnd())
                onContentHeightChanged: if (root.stick) Qt.callLater(() => positionViewAtEnd())
                onMovementStarted: root.stick = false
                onAtYEndChanged: if (atYEnd) root.stick = true
            }

            // Thin scroll indicator.
            Rectangle {
                visible: list.contentHeight > list.height
                x: parent.width - Theme.border
                y: list.visibleArea.yPosition * parent.height
                width: Theme.border
                height: Math.max(Theme.pad, list.visibleArea.heightRatio * parent.height)
                color: Theme.edge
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
                detailBelow: root.pickerKind !== "models"

                onPicked: item => root.choose(item)
                onDismissed: root.closePicker()
            }
        }

        // Requests the agent is waiting on, above the composer.
        ApprovalCard {
            id: approvalCard

            Layout.fillWidth: true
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

        // Composer.
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.min(composerMax, composer.contentHeight + 2 * Theme.pad)
            readonly property int composerMax: Math.round(Theme.fontSize * 1.4) * 8 + 2 * Theme.pad
            color: Theme.bgAlt
            border.width: Theme.border
            border.color: composer.activeFocus ? Theme.accent : Theme.edge

            Flickable {
                id: composerFlick

                anchors.fill: parent
                anchors.margins: Theme.pad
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
                        width: Math.round(Theme.fontSize * 0.6)
                        color: Theme.accent
                        opacity: 0.6
                    }
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.hintingPreference: Font.PreferFullHinting
                    renderType: TextEdit.NativeRendering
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

                    PixelText {
                        visible: composer.text.length === 0
                        width: composer.width
                        elide: Text.ElideRight
                        color: Theme.muted
                        text: root.questionUp && questionCard.wantsText ? "answer: " + questionCard.textPrompt
                            : root.working ? "queue a follow-up  \u00b7  Enter sends, CANCEL interrupts"
                            : root.canSend ? "message  \u00b7  / commands  \u00b7  Enter sends, Shift+Enter newline"
                            : root.agentState === "connecting" ? "connecting\u2026"
                            : "agent not running"
                    }
                }
            }
        }
    }
}
