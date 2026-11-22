pragma ComponentBehavior: Bound

import QtQuick
import qs

// Questions the agent asks the user, drawn above the composer.
//
// `question` is { id, items: [{ id, text, choices: [string], multi }] } or
// null; `queued` counts the questions waiting behind it. Each item shows its
// text and, when it has choices, one button per choice (several may be picked
// when `multi`, a second click unpicks). An item without choices is answered
// by typing in the composer: the host offers composer text to acceptText().
//
// The answers map { itemId: string | [string] } goes out through submitted()
// once every item has one. A question with a single single-choice item, or a
// single typed item, submits itself when answered. dismissed() withdraws the
// question.
//
// Keys (the card holds focus after takeFocus()): Left/Right/Up/Down move the
// cursor over every button in reading order (choices, EDIT of a typed answer,
// SUBMIT, DISMISS), Tab/Shift+Tab move it and leave the card past either end
// (stepped), Home/End jump, Enter/Space press the button under the cursor,
// 1-9 pick that choice of the cursor's item, Ctrl+Enter submits, PageUp/
// PageDown scroll, Esc gives the keyboard back (released). The cursor shows
// only while the card has focus.
FocusScope {
    id: root

    property var question: null
    property int queued: 0
    // The items scroll beyond this height.
    property int maxBodyHeight: 240

    signal submitted(var answers)
    signal dismissed
    signal released
    signal stepped(int step)
    // EDIT on a typed answer: the host puts the text back into the composer.
    signal editRequested(string text)

    readonly property string questionId: question ? question.id : ""
    readonly property var items: question && question.items ? question.items : []

    // { itemId: string | [string] }
    property var answers: ({})
    property int cursor: 0

    onQuestionIdChanged: {
        answers = ({});
        cursor = 0;
    }

    function hasChoices(item): bool {
        return !!item.choices && item.choices.length > 0;
    }

    function isAnswered(item): bool {
        const value = answers[item.id];
        return Array.isArray(value) ? value.length > 0 : value !== undefined && value !== "";
    }

    readonly property bool oneShot: items.length === 1 && !items[0].multi
    readonly property bool complete: items.length > 0 && items.every(item => isAnswered(item))

    // First typed item still waiting for its text; -1 when none.
    readonly property int textTarget: {
        for (let i = 0; i < items.length; ++i) {
            if (!hasChoices(items[i]) && !isAnswered(items[i]))
                return i;
        }
        return -1;
    }
    readonly property bool wantsText: textTarget >= 0
    readonly property string textPrompt: textTarget >= 0 ? items[textTarget].text : ""

    // Every button in reading order: { kind: choice | edit | submit | dismiss, item, choice }.
    readonly property var targets: {
        const out = [];
        for (let i = 0; i < items.length; ++i) {
            if (hasChoices(items[i])) {
                for (let j = 0; j < items[i].choices.length; ++j)
                    out.push({ kind: "choice", item: i, choice: j });
            } else if (isAnswered(items[i])) {
                out.push({ kind: "edit", item: i, choice: -1 });
            }
        }
        if (!oneShot)
            out.push({ kind: "submit", item: -1, choice: -1 });
        out.push({ kind: "dismiss", item: -1, choice: -1 });
        return out;
    }

    onTargetsChanged: cursor = Math.min(cursor, targets.length - 1)

    function keyOf(kind: string, item: int, choice: int): string {
        return kind + ":" + item + ":" + choice;
    }

    readonly property string cursorKey: {
        const at = targets[cursor];
        return activeFocus && at ? keyOf(at.kind, at.item, at.choice) : "";
    }

    function setAnswer(id: string, value): void {
        const next = Object.assign({}, answers);
        if (value === undefined)
            delete next[id];
        else
            next[id] = value;
        answers = next;
    }

    function isPicked(item, choice: string): bool {
        const value = answers[item.id];
        if (item.multi)
            return Array.isArray(value) && value.indexOf(choice) >= 0;
        return value === choice;
    }

    function pick(itemIndex: int, choiceIndex: int): void {
        const item = items[itemIndex];
        const choice = item.choices[choiceIndex];
        if (item.multi) {
            const have = Array.isArray(answers[item.id]) ? answers[item.id] : [];
            setAnswer(item.id, have.indexOf(choice) >= 0 ? have.filter(c => c !== choice) : have.concat([choice]));
        } else {
            setAnswer(item.id, answers[item.id] === choice ? undefined : choice);
        }
        if (oneShot && isAnswered(item))
            submit();
    }

    function submit(): void {
        if (complete)
            submitted(answers);
    }

    // The host offers composer text; true when it became an answer.
    function acceptText(text: string): bool {
        if (textTarget < 0)
            return false;
        setAnswer(items[textTarget].id, text);
        if (oneShot)
            submit();
        return true;
    }

    function editAnswer(itemIndex: int): void {
        const id = items[itemIndex].id;
        const text = String(answers[id]);
        setAnswer(id, undefined);
        editRequested(text);
    }

    function press(index: int): void {
        const at = targets[index];
        if (!at)
            return;
        switch (at.kind) {
        case "choice":
            pick(at.item, at.choice);
            break;
        case "edit":
            editAnswer(at.item);
            break;
        case "submit":
            submit();
            break;
        case "dismiss":
            dismissed();
            break;
        }
    }

    // Keyboard to this card, cursor on the first (or last) button.
    function takeFocus(fromEnd: bool): void {
        cursor = fromEnd ? targets.length - 1 : 0;
        forceActiveFocus();
    }

    // Scroll so `button` shows, together with its whole item (the question text
    // above it) when that fits.
    function reveal(button: Item, block: Item): void {
        const whole = block.height <= flick.height;
        const target = whole ? block : button;
        const y = target.mapToItem(flick.contentItem, 0, 0).y;
        if (y < flick.contentY)
            flick.contentY = y;
        else if (y + target.height > flick.contentY + flick.height)
            flick.contentY = y + target.height - flick.height;
    }

    function scrollBody(delta: int): void {
        const max = Math.max(0, flick.contentHeight - flick.height);
        flick.contentY = Math.max(0, Math.min(max, flick.contentY + delta));
    }

    Keys.onPressed: event => {
        const last = targets.length - 1;
        let handled = true;
        switch (event.key) {
        case Qt.Key_Left:
        case Qt.Key_Up:
            cursor = Math.max(0, cursor - 1);
            break;
        case Qt.Key_Right:
        case Qt.Key_Down:
            cursor = Math.min(last, cursor + 1);
            break;
        case Qt.Key_Tab:
            if (cursor >= last)
                stepped(1);
            else
                cursor += 1;
            break;
        case Qt.Key_Backtab:
            if (cursor <= 0)
                stepped(-1);
            else
                cursor -= 1;
            break;
        case Qt.Key_Home:
            cursor = 0;
            break;
        case Qt.Key_End:
            cursor = last;
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (event.modifiers & Qt.ControlModifier)
                submit();
            else
                press(cursor);
            break;
        case Qt.Key_Space:
            press(cursor);
            break;
        case Qt.Key_PageUp:
            scrollBody(-flick.height);
            break;
        case Qt.Key_PageDown:
            scrollBody(flick.height);
            break;
        case Qt.Key_Escape:
            released();
            break;
        default:
            if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
                pickNth(event.key - Qt.Key_1);
            else
                handled = false;
        }
        event.accepted = handled;
    }

    // The Nth choice of the item under the cursor (the first item with choices
    // when the cursor is on a footer button).
    function pickNth(n: int): void {
        const at = targets[cursor];
        let itemIndex = at && at.item >= 0 ? at.item : -1;
        if (itemIndex < 0 || !hasChoices(items[itemIndex])) {
            itemIndex = items.findIndex(item => hasChoices(item));
            if (itemIndex < 0)
                return;
        }
        if (n < items[itemIndex].choices.length)
            pick(itemIndex, n);
    }

    implicitHeight: column.height + 2 * Theme.border

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.width: Theme.border
        border.color: Theme.accent
    }

    Column {
        id: column

        x: Theme.border
        y: Theme.border
        width: root.width - 2 * Theme.border

        Rectangle {
            width: column.width
            height: titleText.implicitHeight + Theme.pad
            color: Theme.bgAlt

            PixelText {
                id: titleText
                x: Theme.pad
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.accent
                text: "QUESTION"
            }

            PixelText {
                anchors.right: parent.right
                anchors.rightMargin: Theme.pad
                anchors.verticalCenter: parent.verticalCenter
                visible: root.queued > 0
                color: Theme.muted
                text: "+" + root.queued + " waiting"
            }
        }

        Item {
            width: column.width
            height: body.height + 2 * Theme.pad

            Column {
                id: body

                x: Theme.pad
                y: Theme.pad
                width: parent.width - 2 * Theme.pad
                spacing: Theme.pad

                Flickable {
                    id: flick

                    width: body.width
                    height: Math.min(itemsColumn.height, root.maxBodyHeight)
                    clip: true
                    contentWidth: width
                    contentHeight: itemsColumn.height
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: itemsColumn

                        width: flick.width - Theme.pad
                        spacing: Theme.pad

                        Repeater {
                            model: root.items

                            delegate: Column {
                                id: block

                                required property var modelData
                                required property int index

                                readonly property bool typed: !root.hasChoices(block.modelData)
                                readonly property bool answered: root.isAnswered(block.modelData)

                                width: itemsColumn.width
                                spacing: Math.round(Theme.pad / 2)

                                PixelText {
                                    width: block.width
                                    wrapMode: Text.Wrap
                                    text: (root.items.length > 1 ? (block.index + 1) + ". " : "") + block.modelData.text
                                }

                                Flow {
                                    visible: !block.typed
                                    width: block.width
                                    spacing: Math.round(Theme.pad / 2)

                                    Repeater {
                                        model: block.typed ? [] : block.modelData.choices

                                        delegate: PixelButton {
                                            id: choiceButton

                                            required property string modelData
                                            required property int index

                                            readonly property bool selected: root.isPicked(block.modelData, choiceButton.modelData)

                                            label: (block.modelData.multi ? (choiceButton.selected ? "[x] " : "[ ] ") : "") + choiceButton.modelData
                                            toggled: choiceButton.selected
                                            marked: root.cursorKey === root.keyOf("choice", block.index, choiceButton.index)
                                            onMarkedChanged: if (marked) root.reveal(choiceButton, block)
                                            onClicked: root.pick(block.index, choiceButton.index)
                                        }
                                    }
                                }

                                // Typed item: the composer holds the answer.
                                Item {
                                    visible: block.typed
                                    width: block.width
                                    height: Math.max(typedText.implicitHeight, editButton.visible ? editButton.height : 0)

                                    PixelText {
                                        id: typedText
                                        anchors.left: parent.left
                                        anchors.right: editButton.visible ? editButton.left : parent.right
                                        anchors.rightMargin: editButton.visible ? Theme.pad : 0
                                        wrapMode: Text.Wrap
                                        color: block.answered ? Theme.fg : Theme.accentDim
                                        text: block.answered ? "\u25b8 " + root.answers[block.modelData.id]
                                            : "\u25b8 type the answer in the composer, Enter " + (root.oneShot ? "submits it" : "keeps it")
                                    }

                                    PixelButton {
                                        id: editButton
                                        anchors.right: parent.right
                                        visible: block.answered
                                        label: "EDIT"
                                        marked: root.cursorKey === root.keyOf("edit", block.index, -1)
                                        onMarkedChanged: if (marked) root.reveal(editButton, block)
                                        onClicked: root.editAnswer(block.index)
                                    }
                                }
                            }
                        }
                    }

                    // Thin scroll indicator, like the transcript's.
                    Rectangle {
                        visible: flick.contentHeight > flick.height
                        x: flick.width - Theme.border
                        y: flick.contentY + flick.visibleArea.yPosition * flick.height
                        width: Theme.border
                        height: Math.max(Theme.pad, flick.visibleArea.heightRatio * flick.height)
                        color: Theme.edge
                    }
                }

                Row {
                    spacing: Math.round(Theme.pad / 2)

                    PixelButton {
                        visible: !root.oneShot
                        label: "SUBMIT"
                        enabled: root.complete
                        marked: root.cursorKey === root.keyOf("submit", -1, -1)
                        onClicked: root.submit()
                    }

                    PixelButton {
                        label: "DISMISS"
                        marked: root.cursorKey === root.keyOf("dismiss", -1, -1)
                        onClicked: root.dismissed()
                    }
                }

                PixelText {
                    width: body.width
                    wrapMode: Text.Wrap
                    color: Theme.muted
                    text: root.activeFocus ? "arrows move  \u00b7  Enter picks  \u00b7  Ctrl+Enter submits  \u00b7  Esc back"
                        : root.wantsText ? "Tab for the buttons"
                        : "Tab to answer"
                }
            }
        }
    }
}
