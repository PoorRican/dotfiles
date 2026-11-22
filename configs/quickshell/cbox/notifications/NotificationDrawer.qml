pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.panel

// The history drawer, the content of the notifications drop-down: what came in,
// grouped by application (the group with the newest notification first), newest
// first within a group. Actions work while the sender still waits.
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

    implicitWidth: 480
    implicitHeight: header.height + (notice.visible ? notice.height : 0)
        + (flat.length === 0 ? empty.height : Math.min(maxBodyHeight, list.contentHeight)) + footer.height

    function ago(time: real): string {
        const seconds = Math.max(0, Math.round((now - time) / 1000));
        if (seconds < 60)
            return "now";
        if (seconds < 3600)
            return Math.floor(seconds / 60) + "m";
        if (seconds < 86400)
            return Math.floor(seconds / 3600) + "h";
        return Math.floor(seconds / 86400) + "d";
    }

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

    Rectangle {
        id: header

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Theme.fontSize + 2 * Theme.pad
        color: Theme.bgAlt

        PixelText {
            anchors.left: parent.left
            anchors.leftMargin: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            text: "notifications" + (root.flat.length > 0 ? " (" + root.flat.length + ")" : "")
            color: Theme.accent
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.pad / 2

            PixelButton {
                label: NotificationCenter.dnd ? "dnd on" : "dnd off"
                toggled: NotificationCenter.dnd
                onClicked: NotificationCenter.toggleDnd()
            }

            PixelButton {
                label: "clear all"
                enabled: root.flat.length > 0
                onClicked: NotificationCenter.clearAll()
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Theme.border
            color: Theme.edge
        }
    }

    // Another daemon holds the notification bus name.
    Rectangle {
        id: notice

        visible: NotificationCenter.blocked
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: header.bottom
        height: visible ? noticeText.implicitHeight + Theme.pad : 0
        color: "transparent"

        PixelText {
            id: noticeText

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.pad
            anchors.rightMargin: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            text: NotificationCenter.otherName + " (pid " + NotificationCenter.otherPid + ") holds org.freedesktop.Notifications: nothing arrives here until it exits"
            color: Theme.urgent
            wrapMode: Text.Wrap
        }
    }

    PixelText {
        id: empty

        visible: root.flat.length === 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: notice.bottom
        height: visible ? 3 * Theme.fontSize : 0
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: "nothing here"
        color: Theme.muted
    }

    Flickable {
        id: list

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: notice.bottom
        anchors.bottom: footer.top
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

                    width: column.width

                    Rectangle {
                        width: parent.width
                        height: Theme.fontSize + Theme.pad
                        color: Theme.bg

                        PixelText {
                            anchors.left: parent.left
                            anchors.leftMargin: Theme.pad
                            anchors.verticalCenter: parent.verticalCenter
                            text: group.modelData.app + " (" + group.modelData.entries.length + ")"
                            color: Theme.accentDim
                        }

                        PixelButton {
                            anchors.right: parent.right
                            anchors.rightMargin: Theme.pad
                            anchors.verticalCenter: parent.verticalCenter
                            height: Theme.fontSize + Theme.pad - 2
                            label: "clear"
                            onClicked: NotificationCenter.clearApp(group.modelData.app)
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 1
                            color: Theme.edge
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
                            age: root.ago(row.modelData.time)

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

    Rectangle {
        id: footer

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: hints.implicitHeight + Theme.pad
        color: Theme.bg

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Theme.border
            color: Theme.edge
        }

        PixelText {
            id: hints

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.pad
            anchors.rightMargin: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            text: "j/k move  enter,1-9 act  x clear  c app  C all  d dnd"
            color: Theme.muted
            wrapMode: Text.Wrap
        }
    }
}
