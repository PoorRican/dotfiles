pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.deco

// The settings drop-down's content: a title bar, a list of sections on the left
// and the section on show on the right. The sections are the children of this
// item, declared in settings/sections/Sections.qml:
//
//   SectionHost {
//       LookSection {}
//   }
//
// Keys: Tab and Shift+Tab switch section; the rest goes to the section on show
// (SettingsSection.handleKey). Esc is handled by the drop-down. A section taller
// than the room scrolls, following the keyboard cursor.
FocusScope {
    id: root

    default property alias sections: pages.data

    // The drop-down is open.
    property bool opened: false

    // Index of the section on show.
    property int current: 0

    // Room the drop-down may use for the section, in px.
    property int maxBodyHeight: 600

    readonly property var pageList: Array.prototype.slice.call(pages.children)
    readonly property var currentPage: pageList[current] ?? null

    readonly property int tabsWidth: 176
    readonly property int pagesWidth: Math.max(440, ...pageList.map(page => page.implicitWidth))
    readonly property int bodyHeight: Math.max(tabsColumn.height, currentPage !== null ? currentPage.implicitHeight : 0)

    implicitWidth: tabsWidth + 1 + pagesWidth + 2 * Theme.pad
    implicitHeight: header.height + Math.min(maxBodyHeight, bodyHeight) + Theme.pad

    function select(index: int): void {
        if (pageList.length > 0)
            current = (index + pageList.length) % pageList.length;
    }

    function sync(): void {
        for (let i = 0; i < pageList.length; ++i) {
            pageList[i].visible = i === current;
            pageList[i].active = opened && i === current;
        }
    }

    // Scrolls the section so its marked row shows.
    function reveal(): void {
        const page = currentPage;
        if (page === null || page.rows.length === 0)
            return;
        const row = page.rows[Math.min(page.cursor, page.rows.length - 1)];
        const top = row.mapToItem(pages, 0, 0).y;
        if (top < scroller.contentY)
            scroller.contentY = top;
        else if (top + row.height > scroller.contentY + scroller.height)
            scroller.contentY = top + row.height - scroller.height;
    }

    onCurrentChanged: sync()
    onOpenedChanged: sync()
    onPageListChanged: sync()
    Component.onCompleted: sync()

    Connections {
        target: root.currentPage
        ignoreUnknownSignals: true

        function onCursorChanged(): void {
            root.reveal();
        }
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Tab) {
            select(current + 1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Backtab) {
            select(current - 1);
            event.accepted = true;
        } else if (currentPage !== null && currentPage.handleKey(event)) {
            event.accepted = true;
        }
    }

    Item {
        id: header

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 48

        RoleText {
            anchors.left: parent.left
            anchors.leftMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            role: "heading"
            text: "settings"
            color: Theme.accT
        }

        RoleText {
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            role: "caption"
            text: "up/down row  left/right change  tab section"
            color: Theme.mutedT
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: Theme.edge
        }
    }

    Column {
        id: tabsColumn

        anchors.left: parent.left
        anchors.top: header.bottom
        anchors.topMargin: 8
        width: root.tabsWidth

        Repeater {
            model: root.pageList

            delegate: Item {
                id: tab

                required property var modelData
                required property int index

                readonly property bool isCurrent: root.current === tab.index

                width: root.tabsWidth
                height: 44

                CutShape {
                    anchors.fill: parent
                    anchors.rightMargin: 8
                    visible: tab.isCurrent || tabMouse.containsMouse
                    stair: true
                    fillColor: tab.isCurrent ? Theme.acc16 : Theme.acc10
                }

                RoleText {
                    anchors.left: parent.left
                    anchors.leftMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    role: "tab"
                    text: tab.modelData.title
                    color: tab.isCurrent ? Theme.accT : (tabMouse.containsMouse ? Theme.fg : Theme.fg2)
                }

                // The selected-tab marker: a 2 px accent bar on the divider and a diamond on it.
                Rectangle {
                    visible: tab.isCurrent
                    x: tab.width - 1
                    y: 6
                    width: 2
                    height: tab.height - 12
                    color: Theme.accent
                }

                DiamondMark {
                    visible: tab.isCurrent
                    x: tab.width - 3.5 + 0.5
                    y: Math.round(tab.height / 2 - 3.5)
                    size: 7
                }

                MouseArea {
                    id: tabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.select(tab.index)
                }
            }
        }
    }

    // Divider between the section list and the section.
    Rectangle {
        anchors.left: tabsColumn.right
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        width: 1
        color: Theme.edge
    }

    Flickable {
        id: scroller

        anchors.left: tabsColumn.right
        anchors.leftMargin: 1 + Theme.pad
        anchors.right: parent.right
        anchors.rightMargin: Theme.pad
        anchors.top: header.bottom
        anchors.topMargin: 8
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.pad / 2
        clip: true
        contentWidth: width
        contentHeight: pages.height
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds

        Item {
            id: pages

            width: scroller.width
            height: root.currentPage !== null ? root.currentPage.implicitHeight : 0
        }
    }
}
