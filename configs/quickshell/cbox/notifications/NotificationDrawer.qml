pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "Age.js" as Age
import qs
import qs.deco

// The history drawer, the content of the notifications drop-down: what came in,
// grouped by application (the group with the newest notification first), newest
// first within a group. Actions work while the sender still waits. It draws no
// glass and no frame of its own (the drop-down does) and pads itself: 26 px at the
// sides, 18 px at the top, 22 px at the bottom; the list reaches 12 px into the
// side margins so that a marked row's fill and bar have room.
//
// Keys:   j / k, Up / Down   move      Home / End   first / last
//         Enter              run the default action (else the first one)
//         1 .. 9             run that action button
//         x / Delete         clear this notification
//         c                  clear this application's notifications
//         C                  clear everything
//         d                  do-not-disturb on/off
//         Esc                close (the drop-down does it)
FocusScope {
    id: root

    // The drop-down is open.
    property bool opened: false

    // Room the drawer may use for the list, in px.
    property int maxBodyHeight: 600

    readonly property var groups: NotificationCenter.groups
    // The entries in the order they are listed.
    readonly property var flat: groups.reduce((all, group) => all.concat(group.entries), [])

    // The keyboard cursor: an index into `flat`, kept on the same notification
    // (by `cursorSeq`) while the list changes.
    property int cursor: 0
    property int cursorSeq: -1
    readonly property var current: flat.length > 0 ? flat[Math.min(cursor, flat.length - 1)] : null

    // The notifications that were unread when the drawer opened.
    property var fresh: []
    property real now: Date.now()

    readonly property int padX: 26
    readonly property int padTop: 18
    readonly property int padBottom: 22

    implicitWidth: 520
    implicitHeight: padTop + chrome.height + padBottom

    function select(index: int): void {
        if (flat.length === 0)
            return;
        cursor = Math.max(0, Math.min(flat.length - 1, index));
        cursorSeq = flat[cursor].seq;
        if (cursor === 0)
            list.contentY = 0;
    }

    // Scrolls so `item` (a row) shows.
    function reveal(item: Item): void {
        const top = item.mapToItem(column, 0, 0).y;
        if (top < list.contentY)
            list.contentY = top;
        else if (top + item.height > list.contentY + list.height)
            list.contentY = top + item.height - list.height;
    }

    // Enter and a click: the default action, or (Enter only) the first button.
    function activate(entry: var, fallback: bool): void {
        if (entry === null || !entry.live)
            return;
        if (entry.hasDefault)
            NotificationCenter.invokeAction(entry, "default");
        else if (fallback && entry.actions.length > 0)
            NotificationCenter.invokeAction(entry, entry.actions[0].identifier);
    }

    onFlatChanged: {
        const index = flat.findIndex(entry => entry.seq === cursorSeq);
        cursor = index >= 0 ? index : Math.max(0, Math.min(cursor, flat.length - 1));
        cursorSeq = flat.length > 0 ? flat[cursor].seq : -1;
    }

    onOpenedChanged: {
        if (opened) {
            fresh = NotificationCenter.history.filter(entry => entry.unread).map(entry => entry.seq);
            NotificationCenter.markAllRead();
            now = Date.now();
            cursor = 0;
            cursorSeq = flat.length > 0 ? flat[0].seq : -1;
            list.contentY = 0;
        } else {
            NotificationCenter.markAllRead();
            fresh = [];
        }
    }

    Timer {
        interval: 30000
        repeat: true
        running: root.opened
        onTriggered: root.now = Date.now()
    }

    Keys.onPressed: event => {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return;
        const entry = root.current;
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        let handled = true;
        switch (event.key) {
        case Qt.Key_Up:
        case Qt.Key_K:
            select(cursor - 1);
            break;
        case Qt.Key_Down:
        case Qt.Key_J:
            select(cursor + 1);
            break;
        case Qt.Key_Home:
            select(0);
            break;
        case Qt.Key_End:
            select(flat.length - 1);
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            activate(entry, true);
            break;
        case Qt.Key_X:
        case Qt.Key_Delete:
            if (entry !== null)
                NotificationCenter.clearEntry(entry);
            break;
        case Qt.Key_C:
            if (shift)
                NotificationCenter.clearAll();
            else if (entry !== null)
                NotificationCenter.clearApp(entry.appName);
            break;
        case Qt.Key_D:
            NotificationCenter.toggleDnd();
            break;
        default:
            if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && entry !== null && entry.live) {
                const action = entry.actions[event.key - Qt.Key_1];
                if (action !== undefined)
                    NotificationCenter.invokeAction(entry, action.identifier);
            } else {
                handled = false;
            }
        }
        event.accepted = handled;
    }

    // A caption, a hairline to the right edge, and what the caption's row carries at the right.
    component RuleRow: Item {
        id: rule

        property alias text: caption.text
        property alias note: count.text
        // The room the row's own controls take at the right edge.
        property real reserved: 0

        width: parent ? parent.width : 0

        RoleText {
            id: caption

            anchors.verticalCenter: parent.verticalCenter
            role: "label"
            color: Theme.fg2
        }

        RoleText {
            id: count

            anchors.left: caption.right
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            role: "label"
            color: Theme.mutedT
        }

        Rectangle {
            x: (count.text !== "" ? count.x + count.width : caption.x + caption.width) + 14
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, rule.width - x - rule.reserved)
            height: 1
            color: Theme.edge
        }
    }

    Column {
        id: chrome

        x: root.padX
        y: root.padTop
        width: root.width - 2 * root.padX
        spacing: 12

        // The title, the do-not-disturb switch and the one clear for everything.
        RuleRow {
            height: 28
            text: "notifications"
            note: root.flat.length > 0 ? String(root.flat.length) : ""
            reserved: controls.width + 14

            Row {
                id: controls

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Button {
                    label: NotificationCenter.dnd ? "dnd on" : "dnd off"
                    toggled: NotificationCenter.dnd
                    onClicked: NotificationCenter.toggleDnd()
                }

                Button {
                    label: "clear all"
                    enabled: root.flat.length > 0
                    onClicked: NotificationCenter.clearAll()
                }
            }
        }

        // Do not disturb is on.
        RoleText {
            visible: NotificationCenter.dnd
            width: parent.width
            role: "note"
            text: "Do not disturb is on. Popups are silenced, critical ones still show; everything is kept here."
            color: Theme.mutedT
            wrapMode: Text.Wrap
        }

        // Another daemon holds the notification bus name.
        Item {
            id: notice

            visible: NotificationCenter.blocked
            width: parent.width
            height: visible ? Math.max(40, noticeText.implicitHeight + 20) : 0

            CutShape {
                anchors.fill: parent
                cut: Theme.cutSmall
                fillColor: Theme.urg14
                frame: "secondary"
                lineColor: Theme.alpha(Theme.urgent, 0.55)
            }

            CutShape {
                id: noticeMark

                x: 14
                y: 10
                width: 20
                height: 20
                stair: true
                cut: 4
                steps: 1
                fillColor: Theme.urgent

                RoleText {
                    x: Math.round((noticeMark.width - inkWidth) / 2)
                    y: Math.round((noticeMark.height - implicitHeight) / 2)
                    role: "label"
                    text: "!"
                    color: Theme.fg
                }
            }

            RoleText {
                id: noticeText

                x: 46
                y: 10
                width: parent.width - 46 - 14
                role: "note"
                text: NotificationCenter.otherName + " (pid " + NotificationCenter.otherPid + ") holds org.freedesktop.Notifications: nothing arrives here until it exits."
                color: Theme.fg2
                wrapMode: Text.Wrap
            }
        }

        // The list, or what shows instead of it.
        Item {
            id: bodyArea

            width: parent.width
            height: root.flat.length === 0 ? empty.height : Math.min(root.maxBodyHeight, list.contentHeight)

            Column {
                id: empty

                visible: root.flat.length === 0
                width: parent.width
                height: visible ? 112 : 0
                spacing: 14
                topPadding: 38

                DiamondMark {
                    anchors.horizontalCenter: parent.horizontalCenter
                    kind: "hollow"
                    size: 12
                    color: Theme.mutedT
                }

                RoleText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    role: "value"
                    font.italic: true
                    text: "Nothing here"
                    color: Theme.fg2
                }
            }

            Flickable {
                id: list

                x: -12
                width: parent.width + 24
                height: parent.height
                visible: root.flat.length > 0
                clip: true
                contentWidth: width
                contentHeight: column.height
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: column

                    width: list.width

                    Repeater {
                        model: root.groups

                        delegate: Column {
                            id: group

                            required property var modelData
                            required property int index

                            width: column.width

                            // The application, how many, and one clear for all of them.
                            Item {
                                width: parent.width
                                height: group.index === 0 ? 30 : 44

                                RuleRow {
                                    x: 12
                                    y: group.index === 0 ? 0 : 14
                                    width: parent.width - 24
                                    height: 30
                                    text: group.modelData.app
                                    note: String(group.modelData.entries.length)
                                    reserved: groupClear.width + 14

                                    Button {
                                        id: groupClear

                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        height: 24
                                        label: "clear"
                                        onClicked: NotificationCenter.clearApp(group.modelData.app)
                                    }
                                }
                            }

                            Repeater {
                                model: group.modelData.entries

                                delegate: NotificationRow {
                                    id: row

                                    required property var modelData

                                    entry: row.modelData
                                    width: group.width
                                    marked: root.opened && root.current === row.modelData
                                    fresh: root.fresh.indexOf(row.modelData.seq) >= 0 || row.modelData.unread
                                    age: Age.ago(root.now, row.modelData.time)

                                    onMarkedChanged: {
                                        if (marked)
                                            root.reveal(row);
                                    }
                                    onEntered: root.select(root.flat.indexOf(row.modelData))
                                    onActivated: root.activate(row.modelData, false)
                                    onCleared: NotificationCenter.clearEntry(row.modelData)
                                    onActionTriggered: identifier => NotificationCenter.invokeAction(row.modelData, identifier)
                                }
                            }
                        }
                    }
                }
            }

            // Where the list is, when it is longer than the room: a hairline thumb in the margin.
            Rectangle {
                visible: list.visible && list.contentHeight > list.height
                x: parent.width + 8
                y: Math.round(list.height * list.contentY / list.contentHeight)
                width: 2
                height: Math.max(16, Math.round(list.height * list.height / list.contentHeight))
                color: Theme.muted
            }
        }

        // What the keys do.
        Item {
            width: parent.width
            height: hints.implicitHeight + 14

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.edge
            }

            RoleText {
                id: hints

                y: 14
                width: parent.width
                role: "caption"
                text: "j/k move  enter, 1-9 act  x clear  c app  shift c all  d dnd"
                color: Theme.mutedT
                wrapMode: Text.Wrap
            }
        }
    }
}
