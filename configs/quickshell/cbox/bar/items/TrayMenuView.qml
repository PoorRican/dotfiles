pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.deco

// The context menu of one system tray item, drawn in the shell's own look
// instead of a platform menu. `trayItem` is a SystemTrayItem; its dbusmenu is
// read through QsMenuOpener and an entry is activated by calling its
// `triggered()` signal, as the Quickshell docs describe. Quickshell has already
// taken the mnemonic underscores out of the entry texts.
//
// A submenu replaces the list (a header row leads back); there is no nesting of
// windows. Every level entered keeps its own QsMenuOpener until it is left:
// pointing one opener at a submenu would let go of the menu above it, and with
// it the entries it holds.
//
// Keys: Up/Down or k/j move the mark, Home/End jump, Enter or Space activates,
// Right or l opens a submenu, Left, h or Backspace goes back. Esc is handled by
// the drop-down.
//
// It draws no glass or frame of its own (the drop-down is the sheet) and lays out in
// the width it is given. The mark, whether from the keys or the pointer, is a faint
// accent plate with a short accent bar on its left edge; check boxes are squares and
// radio buttons diamonds, filled in accent when on.
FocusScope {
    id: root

    property var trayItem: null
    // The drop-down is open; each time it opens the view starts at the top level.
    property bool opened: false

    readonly property int rowHeight: 34
    readonly property int separatorHeight: 13
    readonly property int inset: 10
    readonly property int maxHeight: Desktop.screen !== null ? Math.round(Desktop.screen.height * 0.6) : 600

    // The levels entered below the item's own menu: [{ opener, title }].
    property var stack: []
    readonly property var rootMenu: trayItem !== null && trayItem.hasMenu ? trayItem.menu : null

    // The opener of the level on show.
    readonly property var current: stack.length > 0 ? stack[stack.length - 1].opener : rootOpener

    // Row under the keyboard mark or the pointer; -1 none.
    property int marked: -1

    readonly property var entries: current.children.values

    // Height of all rows, computed instead of read from the ListView, which only
    // knows the rows it has built.
    readonly property int listHeight: {
        let h = 0;
        for (let i = 0; i < entries.length; ++i)
            h += entries[i].isSeparator ? separatorHeight : rowHeight;
        return Math.max(h, rowHeight);
    }

    implicitWidth: 300
    implicitHeight: inset + (stack.length > 0 ? rowHeight : 0) + Math.min(maxHeight, listHeight) + inset

    signal closeRequested

    function selectable(index: int): bool {
        const e = entries[index];
        return e !== undefined && !e.isSeparator && e.enabled;
    }

    function markFirst(): void {
        marked = -1;
        for (let i = 0; i < entries.length; ++i) {
            if (selectable(i)) {
                marked = i;
                return;
            }
        }
    }

    // Moves the mark to the next selectable row in direction `dir` (1 or -1), without wrapping.
    function step(dir: int): void {
        for (let i = marked + dir; i >= 0 && i < entries.length; i += dir) {
            if (selectable(i)) {
                marked = i;
                list.positionViewAtIndex(i, ListView.Contain);
                return;
            }
        }
    }

    function jump(last: bool): void {
        marked = last ? entries.length : -1;
        step(last ? -1 : 1);
    }

    function activate(index: int): void {
        if (!selectable(index))
            return;
        const e = entries[index];
        if (e.hasChildren) {
            stack = stack.concat([{ opener: openerFactory.createObject(root, { menu: e }), title: e.text }]);
            return;
        }
        e.triggered();
        closeRequested();
    }

    function back(): void {
        if (stack.length === 0)
            return;
        const left = stack[stack.length - 1];
        stack = stack.slice(0, stack.length - 1);
        left.opener.destroy();
    }

    function reset(): void {
        while (stack.length > 0)
            back();
    }

    // The menu's layout arrives after its level is set.
    onEntriesChanged: {
        if (marked < 0 || !selectable(marked))
            markFirst();
    }
    onCurrentChanged: Qt.callLater(markFirst)
    onTrayItemChanged: reset()
    onOpenedChanged: {
        if (opened) {
            reset();
            markFirst();
        }
    }

    QsMenuOpener {
        id: rootOpener
        menu: root.rootMenu
    }

    Component {
        id: openerFactory
        QsMenuOpener {}
    }

    Keys.onPressed: event => {
        event.accepted = true;
        switch (event.key) {
        case Qt.Key_Up:
        case Qt.Key_K:
            step(-1);
            break;
        case Qt.Key_Down:
        case Qt.Key_J:
            step(1);
            break;
        case Qt.Key_Home:
            jump(false);
            break;
        case Qt.Key_End:
            jump(true);
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            activate(marked);
            break;
        case Qt.Key_Right:
        case Qt.Key_L:
            if (marked >= 0 && entries[marked] !== undefined && entries[marked].hasChildren)
                activate(marked);
            break;
        case Qt.Key_Left:
        case Qt.Key_H:
        case Qt.Key_Backspace:
            back();
            break;
        default:
            event.accepted = false;
        }
    }

    // A faint plate with a bar on its left edge: the mark of a row, and of the way back.
    component MarkPlate: Item {
        property bool lit: false

        CutShape {
            anchors.fill: parent
            stair: true
            fillColor: parent.lit ? Theme.acc10 : "transparent"
        }

        Rectangle {
            x: 0
            y: 6
            width: 2
            height: parent.height - 12
            color: Theme.accent
            visible: parent.lit
        }
    }

    // Back row of a submenu.
    Item {
        id: backRow

        visible: root.stack.length > 0
        x: root.inset
        y: root.inset
        width: parent.width - 2 * root.inset
        height: visible ? root.rowHeight : 0

        MarkPlate {
            anchors.fill: parent
            lit: backMouse.containsMouse
        }

        Icon {
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            glyph: "\uf104"
            size: 14
            color: Theme.accT
        }

        RoleText {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: 40
            anchors.right: parent.right
            anchors.rightMargin: 14
            elide: Text.ElideRight
            role: "value"
            text: root.stack.length > 0 ? root.stack[root.stack.length - 1].title : ""
            color: Theme.accT
        }

        MouseArea {
            id: backMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.back()
        }
    }

    ListView {
        id: list

        x: root.inset
        y: root.inset + backRow.height
        width: parent.width - 2 * root.inset
        height: parent.height - y - root.inset
        clip: true
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        model: root.current.children

        delegate: Item {
            id: row

            required property var modelData
            required property int index

            readonly property var entry: row.modelData
            readonly property bool isMarked: root.marked === row.index && !row.entry.isSeparator
            readonly property bool hasButton: !row.entry.isSeparator && row.entry.buttonType !== QsMenuButtonType.None
            readonly property bool isRadio: row.entry.buttonType === QsMenuButtonType.RadioButton
            readonly property bool isOn: row.entry.checkState === Qt.Checked

            width: list.width
            height: row.entry.isSeparator ? root.separatorHeight : root.rowHeight

            Rectangle {
                visible: row.entry.isSeparator
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                height: 1
                color: Theme.edge
            }

            MarkPlate {
                visible: !row.entry.isSeparator
                anchors.fill: parent
                lit: row.isMarked
            }

            // Check box / radio button marker: a diamond for a radio button, a small
            // square for a check box, solid accent when on.
            Item {
                id: mark

                visible: row.hasButton
                x: 16
                anchors.verticalCenter: parent.verticalCenter
                width: 12
                height: 12

                DiamondMark {
                    anchors.centerIn: parent
                    visible: row.isRadio
                    kind: row.isOn ? "solid" : "hollow"
                    size: 10
                    color: !row.entry.enabled ? Theme.mutedT : (row.isOn ? Theme.accent : Theme.mutedT)
                }

                CutShape {
                    anchors.centerIn: parent
                    visible: !row.isRadio
                    width: 10
                    height: 10
                    cut: 0
                    cutTopLeft: false
                    cutTopRight: false
                    cutBottomRight: false
                    cutBottomLeft: false
                    fillColor: row.isOn && row.entry.enabled ? Theme.accent : "transparent"
                    frame: "secondary"
                    lineColor: !row.entry.enabled ? Theme.mutedT : (row.isOn ? Theme.accent : Theme.mutedT)
                }
            }

            Image {
                visible: !row.entry.isSeparator && row.entry.icon !== "" && !mark.visible
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                source: row.entry.icon
                sourceSize.width: 16
                sourceSize.height: 16
            }

            RoleText {
                visible: !row.entry.isSeparator
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 14 + 28
                anchors.right: arrow.visible ? arrow.left : parent.right
                anchors.rightMargin: 14
                elide: Text.ElideRight
                role: "value"
                text: row.entry.text
                color: !row.entry.enabled ? Theme.mutedT : (row.isMarked ? Theme.accT : Theme.fg)
            }

            Icon {
                id: arrow

                visible: !row.entry.isSeparator && row.entry.hasChildren
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                anchors.rightMargin: 12
                glyph: "\uf105"
                size: 14
                color: row.entry.enabled ? Theme.accentDim : Theme.mutedT
            }

            MouseArea {
                anchors.fill: parent
                enabled: !row.entry.isSeparator
                hoverEnabled: true
                cursorShape: row.entry.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onEntered: {
                    if (row.entry.enabled)
                        root.marked = row.index;
                }
                onClicked: root.activate(row.index)
            }
        }
    }
}
