pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.deco

// Keyboard-driven list drawn over the transcript: the session, mode, model and
// skill pickers of AgentTab all use it.
//
// `items` is [{ id, name, detail, current }]; `current` rows get a marker and
// are where the selection starts. Keys (the list holds focus after open()):
// Up/Down/PageUp/PageDown/Home/End move, Enter picks, Esc dismisses, any
// printable key narrows the list (case-insensitive match on name or detail),
// Backspace widens it. The mouse picks on click.
FocusScope {
    id: root

    property var items: []
    property string title: ""
    // One muted line (wraps to two) under the title: shortcut and key help.
    property string hint: ""
    property string emptyText: "nothing to choose"
    // false: detail sits right-aligned on the name's line; true: on its own
    // line(s) below (long descriptions).
    property bool detailBelow: false

    property string filter: ""

    signal picked(var item)
    signal dismissed

    readonly property var shown: {
        const all = root.items || [];
        const q = root.filter.toLowerCase();
        if (q === "")
            return all;
        return all.filter(it => it.name.toLowerCase().indexOf(q) >= 0
            || (it.detail || "").toLowerCase().indexOf(q) >= 0);
    }

    implicitHeight: titleBar.height + Math.max(Theme.fontSize + 2 * Theme.pad, list.contentHeight) + 2 * Theme.border

    // Start over: no filter, selection on the current item, list focused.
    function open(): void {
        filter = "";
        home();
        forceActiveFocus();
    }

    // Selection to the current item (the first match while filtering), scrolled
    // into view. Runs whenever the list contents change.
    function home(): void {
        let at = 0;
        const rows = shown;
        for (let i = 0; filter === "" && i < rows.length; ++i) {
            if (rows[i].current) {
                at = i;
                break;
            }
        }
        list.currentIndex = at;
        list.positionViewAtIndex(at, ListView.Contain);
    }

    function move(to: int): void {
        list.currentIndex = Math.max(0, Math.min(list.count - 1, to));
    }

    function pick(i: int): void {
        if (i >= 0 && i < list.count)
            root.picked(shown[i]);
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.width: Theme.border
        border.color: Theme.accent
    }

    Rectangle {
        id: titleBar

        x: Theme.border
        y: Theme.border
        width: root.width - 2 * Theme.border
        height: headerColumn.implicitHeight + Theme.pad
        color: Theme.bgAlt

        Column {
            id: headerColumn

            x: Theme.pad
            width: titleBar.width - 2 * Theme.pad
            anchors.verticalCenter: parent.verticalCenter

            Item {
                width: headerColumn.width
                height: titleText.implicitHeight

                RoleText {
                    id: titleText
                    color: Theme.accent
                    text: root.title
                }

                RoleText {
                    anchors.right: parent.right
                    visible: root.filter !== ""
                    text: "filter: " + root.filter + "_"
                }
            }

            RoleText {
                visible: root.hint !== ""
                width: headerColumn.width
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: Theme.muted
                text: root.hint
            }
        }
    }

    ListView {
        id: list

        x: Theme.border
        y: titleBar.y + titleBar.height
        width: root.width - 2 * Theme.border
        height: root.height - y - Theme.border
        clip: true
        focus: true
        model: root.shown
        highlightMoveDuration: 0
        keyNavigationEnabled: false
        boundsBehavior: Flickable.StopAtBounds

        // Screen position of the last real mouse motion: a list that scrolls
        // under a parked pointer must not steal the keyboard selection.
        property real pointerX: -1
        property real pointerY: -1

        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        // A new model resets currentIndex; this runs after that.
        onModelChanged: root.home()

        Keys.onPressed: event => {
            const page = Math.max(1, Math.floor(height / (Theme.fontSize + Theme.pad)) - 1);
            let handled = true;
            switch (event.key) {
            case Qt.Key_Up:
                root.move(currentIndex - 1);
                break;
            case Qt.Key_Down:
                root.move(currentIndex + 1);
                break;
            case Qt.Key_PageUp:
                root.move(currentIndex - page);
                break;
            case Qt.Key_PageDown:
                root.move(currentIndex + page);
                break;
            case Qt.Key_Home:
                root.move(0);
                break;
            case Qt.Key_End:
                root.move(count - 1);
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter:
                root.pick(currentIndex);
                break;
            case Qt.Key_Escape:
                root.dismissed();
                break;
            case Qt.Key_Backspace:
                root.filter = root.filter.slice(0, -1);
                break;
            default:
                if ((event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) === 0
                        && event.text.length === 1 && event.text >= " " && event.text !== "\u007f")
                    root.filter += event.text;
                else
                    handled = false;
            }
            event.accepted = handled;
        }

        delegate: Rectangle {
            id: entry

            required property var modelData
            required property int index

            readonly property int vpad: Math.round(Theme.pad / 2)
            readonly property bool sideDetail: !root.detailBelow && detailText.text !== ""

            width: list.width
            height: body.height + 2 * vpad
            color: ListView.isCurrentItem ? Theme.bgAlt : "transparent"

            RoleText {
                x: Theme.pad
                y: entry.vpad
                color: Theme.accent
                text: entry.modelData.current ? "\u25cf" : " "
            }

            Item {
                id: body

                x: Theme.pad + Theme.fontSize
                y: entry.vpad
                width: entry.width - x - Theme.pad
                height: nameText.implicitHeight + (below.visible ? below.implicitHeight : 0)

                RoleText {
                    id: nameText
                    width: entry.sideDetail ? body.width - detailText.width - Theme.pad : body.width
                    elide: Text.ElideRight
                    text: entry.modelData.name
                }

                // Right-aligned on the name's line (detailBelow off).
                RoleText {
                    id: detailText
                    anchors.right: parent.right
                    width: Math.min(implicitWidth, Math.round(body.width * 0.45))
                    visible: entry.sideDetail
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignRight
                    color: Theme.muted
                    text: root.detailBelow ? "" : (entry.modelData.detail || "")
                }

                RoleText {
                    id: below
                    y: nameText.implicitHeight
                    width: body.width
                    visible: root.detailBelow && text !== ""
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: Theme.muted
                    text: root.detailBelow ? (entry.modelData.detail || "") : ""
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: mouse => {
                    const at = mapToGlobal(mouse.x, mouse.y);
                    if (at.x === list.pointerX && at.y === list.pointerY)
                        return;
                    list.pointerX = at.x;
                    list.pointerY = at.y;
                    list.currentIndex = entry.index;
                }
                onClicked: root.pick(entry.index)
            }
        }

        RoleText {
            anchors.centerIn: parent
            visible: list.count === 0
            color: Theme.muted
            text: root.filter !== "" ? "no match" : root.emptyText
        }
    }

    // Thin scroll indicator, like the transcript's.
    Rectangle {
        visible: list.contentHeight > list.height
        x: root.width - Theme.border * 2
        y: list.y + list.visibleArea.yPosition * list.height
        width: Theme.border
        height: Math.max(Theme.pad, list.visibleArea.heightRatio * list.height)
        color: Theme.edge
    }
}
