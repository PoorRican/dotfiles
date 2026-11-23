pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.deco

// A permission request from the agent, drawn above the composer as a focused card (the
// primary line pair: it demands an answer): the word APPROVAL, the title, the detail in
// a recessed code plane and one button per choice. The deny choice is red (Button `danger`).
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

    implicitHeight: card.implicitHeight

    // The card eases in when it appears.
    onVisibleChanged: {
        if (visible)
            enter.restart();
    }

    ParallelAnimation {
        id: enter

        NumberAnimation {
            target: root
            property: "opacity"
            from: 0
            to: 1
            duration: Theme.durBase
            easing.type: Theme.easeOut
        }

        NumberAnimation {
            target: lift
            property: "y"
            from: 8
            to: 0
            duration: Theme.durBase
            easing.type: Theme.easeOut
        }
    }

    transform: Translate {
        id: lift
    }

    Card {
        id: card

        anchors.fill: parent
        selected: true
        implicitHeight: column.implicitHeight + 36

        Column {
            id: column

            x: 22
            y: 18
            width: card.width - 44
            spacing: 12

            Item {
                width: column.width
                height: headline.implicitHeight

                RoleText {
                    id: headline

                    role: "label"
                    color: Theme.accT
                    text: "approval"
                }

                RoleText {
                    anchors.right: parent.right
                    anchors.verticalCenter: headline.verticalCenter
                    visible: root.queued > 0
                    role: "caption"
                    color: Theme.mutedT
                    text: "+" + root.queued + " waiting"
                }
            }

            RoleText {
                width: column.width
                role: "subtitle"
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                text: root.request ? root.request.title : ""
            }

            // The detail: what is about to run, in a recessed plane.
            Item {
                width: column.width
                height: detailFlick.height + 24
                visible: detailText.text !== ""

                CutShape {
                    anchors.fill: parent
                    cut: Theme.cutSmall
                    fillColor: Theme.alpha(Theme.ink, 0.70)
                    frame: "secondary"
                    lineColor: Theme.edge
                }

                Flickable {
                    id: detailFlick

                    x: 14
                    y: 12
                    width: parent.width - 28
                    height: Math.min(detailText.implicitHeight, root.maxBodyHeight)
                    clip: true
                    contentWidth: width
                    contentHeight: detailText.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    RoleText {
                        id: detailText

                        width: detailFlick.width - 8
                        wrapMode: Text.Wrap
                        color: Theme.fg2
                        text: root.request && root.request.detail ? root.request.detail : ""
                    }
                }

                ScrollMark {
                    flick: detailFlick
                    x: parent.width - 8
                    y: detailFlick.y
                    height: detailFlick.height
                }
            }

            Flow {
                width: column.width
                spacing: 8

                Repeater {
                    model: root.choices

                    delegate: Button {
                        id: choiceButton

                        required property var modelData
                        required property int index

                        size: "regular"
                        label: (choiceButton.index + 1) + "  " + choiceButton.modelData.label
                        danger: choiceButton.modelData.kind === "deny"
                        marked: root.activeFocus && root.cursor === choiceButton.index
                        onClicked: root.choose(choiceButton.index)
                    }
                }
            }

            RoleText {
                width: column.width
                role: "caption"
                lineHeightMode: Text.ProportionalHeight
                lineHeight: 1.4
                wrapMode: Text.Wrap
                color: Theme.mutedT
                text: root.activeFocus ? "arrows move  \u00b7  enter or 1-" + Math.max(1, root.choices.length) + " chooses  \u00b7  esc back"
                    : "tab to answer"
            }
        }
    }
}
