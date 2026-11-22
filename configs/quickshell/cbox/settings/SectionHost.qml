pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.panel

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

    readonly property int tabsWidth: 120
    readonly property int pagesWidth: Math.max(380, ...pageList.map(page => page.implicitWidth))
    readonly property int bodyHeight: Math.max(tabsColumn.height, currentPage !== null ? currentPage.implicitHeight : 0)

    implicitWidth: tabsWidth + Theme.border + pagesWidth + 2 * Theme.pad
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
            text: "settings"
            color: Theme.accent
        }

        PixelText {
            anchors.right: parent.right
            anchors.rightMargin: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            text: "up/down row  left/right change  tab section"
            color: Theme.muted
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Theme.border
            color: Theme.edge
        }
    }

    Column {
        id: tabsColumn

        anchors.left: parent.left
        anchors.top: header.bottom
        anchors.topMargin: Theme.pad / 2
        width: root.tabsWidth

        Repeater {
            model: root.pageList

            delegate: Item {
                id: tab

                required property var modelData
                required property int index

                readonly property bool isCurrent: root.current === tab.index

                width: root.tabsWidth
                height: Theme.fontSize + 2 * Theme.pad

                Rectangle {
                    anchors.fill: parent
                    color: tab.isCurrent ? Theme.accent : (tabMouse.containsMouse ? Theme.edge : "transparent")
                }

                PixelText {
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.pad
                    anchors.verticalCenter: parent.verticalCenter
                    text: tab.modelData.title
                    color: tab.isCurrent ? Theme.bg : (tabMouse.containsMouse ? Theme.fg : Theme.muted)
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
        width: Theme.border
        color: Theme.edge
    }

    Flickable {
        id: scroller

        anchors.left: tabsColumn.right
        anchors.leftMargin: Theme.border + Theme.pad
        anchors.right: parent.right
        anchors.rightMargin: Theme.pad
        anchors.top: header.bottom
        anchors.topMargin: Theme.pad / 2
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
