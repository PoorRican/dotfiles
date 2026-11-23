pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.deco

// Keyboard-driven list drawn over the transcript: the session, mode, model and
// skill pickers of AgentTab all use it. A quiet card: ink, the secondary line, a
// heading, one line of key hints in capitals, and rows whose highlighted one sits on a
// faint accent plate with an accent mark at its edge.
//
// `items` is [{ id, name, detail, current }]; `current` rows get a solid diamond and
// are where the selection starts. Keys (the list holds focus after open()):
// Up/Down/PageUp/PageDown/Home/End move, Enter picks, Esc dismisses, any
// printable key narrows the list (case-insensitive match on name or detail),
// Backspace widens it, Tab goes one level down in a `completable` list. The mouse picks on click.
FocusScope {
    id: root

    property var items: []
    property string title: ""
    // One quiet line (wraps to two) under the title: shortcut and key help.
    property string hint: ""
    property string emptyText: "nothing to choose"
    // false: detail sits right-aligned on the name's line; true: on its own
    // line(s) below (long descriptions).
    property bool detailBelow: false
    // Tab writes the highlighted name, and a "/", into the filter: a list of paths that
    // goes one level down.
    property bool completable: false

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

    implicitHeight: header.height + Math.max(52, list.contentHeight + 12) + 2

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

    CutShape {
        anchors.fill: parent
        cut: Theme.cutSmall
        fillColor: Theme.alpha(Theme.ink, 0.96)
        frame: "secondary"
        lineColor: root.activeFocus ? Theme.accentDim : Theme.edge
    }

    Item {
        id: header

        x: 1
        y: 1
        width: root.width - 2
        height: headerColumn.implicitHeight + 28

        Column {
            id: headerColumn

            x: 20
            y: 16
            width: header.width - 40
            spacing: 6

            Item {
                width: headerColumn.width
                height: titleText.implicitHeight

                RoleText {
                    id: titleText

                    role: "heading"
                    color: Theme.accT
                    text: root.title
                }

                // What is typed; a long path loses its beginning, not the title.
                RoleText {
                    anchors.right: parent.right
                    anchors.verticalCenter: titleText.verticalCenter
                    width: Math.min(implicitWidth, parent.width - titleText.implicitWidth - 20)
                    visible: root.filter !== ""
                    elide: Text.ElideLeft
                    horizontalAlignment: Text.AlignRight
                    color: Theme.fg2
                    text: root.filter + "\u2502"
                }
            }

            RoleText {
                visible: root.hint !== ""
                width: headerColumn.width
                role: "caption"
                lineHeightMode: Text.ProportionalHeight
                lineHeight: 1.4
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: Theme.mutedT
                text: root.hint
            }
        }

        Rectangle {
            x: 12
            y: header.height - 1
            width: header.width - 24
            height: 1
            color: Theme.alpha(Theme.edge, 0.8)
        }
    }

    ListView {
        id: list

        x: 7
        y: header.y + header.height + 6
        width: root.width - 14
        height: root.height - y - 7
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
            const page = Math.max(1, Math.floor(height / 36) - 1);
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
            case Qt.Key_Tab:
                if (root.completable && currentIndex >= 0 && currentIndex < count)
                    root.filter = root.shown[currentIndex].name + "/";
                else
                    handled = false;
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

        delegate: Item {
            id: entry

            required property var modelData
            required property int index

            readonly property bool sideDetail: !root.detailBelow && detailText.text !== ""
            readonly property bool current: ListView.isCurrentItem

            width: list.width
            height: body.height + 16

            CutShape {
                anchors.fill: parent
                stair: true
                cut: 4
                steps: 1
                fillColor: entry.current ? Theme.acc10 : "transparent"
            }

            Rectangle {
                visible: entry.current
                x: 0
                y: 6
                width: 2
                height: entry.height - 12
                color: Theme.accent
            }

            DiamondMark {
                x: 13
                y: 8 + Math.round((nameText.implicitHeight - height) / 2)
                visible: entry.modelData.current
                size: 8
            }

            Item {
                id: body

                x: 34
                y: 8
                width: entry.width - x - 14
                height: nameText.implicitHeight + (below.visible ? below.implicitHeight + 2 : 0)

                RoleText {
                    id: nameText

                    width: entry.sideDetail ? Math.max(0, body.width - detailText.width - 12) : body.width
                    role: "value"
                    elide: Text.ElideRight
                    color: entry.current ? Theme.fg : Theme.fg2
                    text: entry.modelData.name
                }

                // Right-aligned on the name's line (detailBelow off).
                RoleText {
                    id: detailText

                    anchors.right: parent.right
                    anchors.verticalCenter: nameText.verticalCenter
                    width: Math.min(implicitWidth, Math.round(body.width * 0.45))
                    visible: entry.sideDetail
                    role: "note"
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignRight
                    color: Theme.mutedT
                    text: root.detailBelow ? "" : (entry.modelData.detail || "")
                }

                RoleText {
                    id: below

                    y: nameText.implicitHeight + 2
                    width: body.width
                    visible: root.detailBelow && text !== ""
                    role: "note"
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: Theme.mutedT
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
            role: "note"
            color: Theme.mutedT
            text: root.filter !== "" ? "No match" : root.emptyText
        }
    }

    ScrollMark {
        flick: list
        x: root.width - 7
        y: list.y
        height: list.height
    }
}
