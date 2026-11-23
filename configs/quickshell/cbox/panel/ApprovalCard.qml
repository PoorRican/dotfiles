pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.deco

// A permission request from the agent, drawn above the composer: title, detail
// and one button per choice. The deny choice is red (Button `danger`).
//
// `request` is { id, title, detail, choices: [{ id, label, kind }] } or null;
// `queued` counts the requests waiting behind it. The card answers with
// chosen(choiceId) and never decides anything itself.
//
// Keys (the card holds focus after takeFocus()): Left/Right/Up/Down move the
// cursor, Tab/Shift+Tab move it and leave the card past either end (stepped),
// 1-9 choose that choice, Enter/Space choose the one under the cursor,
// PageUp/PageDown scroll a long detail, Esc gives the keyboard back
// (released). The cursor shows only while the card has focus, so a stray Enter
// elsewhere never answers a request.
FocusScope {
    id: root

    property var request: null
    property int queued: 0
    // The detail scrolls beyond this height.
    property int maxBodyHeight: 160

    signal chosen(string choiceId)
    signal released
    signal stepped(int step)

    readonly property string requestId: request ? request.id : ""
    readonly property var choices: request && request.choices ? request.choices : []
    property int cursor: 0

    onRequestIdChanged: cursor = 0

    // Keyboard to this card, cursor on the first (or last) choice.
    function takeFocus(fromEnd: bool): void {
        cursor = fromEnd ? Math.max(0, choices.length - 1) : 0;
        forceActiveFocus();
    }

    function choose(index: int): void {
        if (index >= 0 && index < choices.length)
            chosen(choices[index].id);
    }

    function scrollDetail(delta: int): void {
        const max = Math.max(0, detailFlick.contentHeight - detailFlick.height);
        detailFlick.contentY = Math.max(0, Math.min(max, detailFlick.contentY + delta));
    }

    Keys.onPressed: event => {
        const last = choices.length - 1;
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
            cursor = Math.max(0, last);
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            choose(cursor);
            break;
        case Qt.Key_PageUp:
            scrollDetail(-detailFlick.height);
            break;
        case Qt.Key_PageDown:
            scrollDetail(detailFlick.height);
            break;
        case Qt.Key_Escape:
            released();
            break;
        default:
            if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
                choose(event.key - Qt.Key_1);
            else
                handled = false;
        }
        event.accepted = handled;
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

            RoleText {
                id: titleText
                x: Theme.pad
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.accent
                text: "APPROVAL"
            }

            RoleText {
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

                RoleText {
                    width: body.width
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    text: root.request ? root.request.title : ""
                }

                Flickable {
                    id: detailFlick

                    width: body.width
                    height: Math.min(detailText.implicitHeight, root.maxBodyHeight)
                    visible: detailText.text !== ""
                    clip: true
                    contentWidth: width
                    contentHeight: detailText.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    RoleText {
                        id: detailText
                        width: detailFlick.width - Theme.pad
                        wrapMode: Text.Wrap
                        color: Theme.muted
                        text: root.request && root.request.detail ? root.request.detail : ""
                    }

                    // Thin scroll indicator, like the transcript's.
                    Rectangle {
                        visible: detailFlick.contentHeight > detailFlick.height
                        x: detailFlick.width - Theme.border
                        y: detailFlick.contentY + detailFlick.visibleArea.yPosition * detailFlick.height
                        width: Theme.border
                        height: Math.max(Theme.pad, detailFlick.visibleArea.heightRatio * detailFlick.height)
                        color: Theme.edge
                    }
                }

                Flow {
                    width: body.width
                    spacing: Math.round(Theme.pad / 2)

                    Repeater {
                        model: root.choices

                        delegate: Button {
                            id: choiceButton

                            required property var modelData
                            required property int index

                            label: (choiceButton.index + 1) + " " + choiceButton.modelData.label
                            danger: choiceButton.modelData.kind === "deny"
                            marked: root.activeFocus && root.cursor === choiceButton.index
                            onClicked: root.choose(choiceButton.index)
                        }
                    }
                }

                RoleText {
                    width: body.width
                    wrapMode: Text.Wrap
                    color: Theme.muted
                    text: root.activeFocus ? "arrows move  \u00b7  Enter or 1-" + Math.max(1, root.choices.length) + " chooses  \u00b7  Esc back"
                        : "Tab to answer"
                }
            }
        }
    }
}
