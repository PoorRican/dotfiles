pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs
import qs.bar
import qs.dropdown
import qs.deco

// The system tray: one icon per StatusNotifierItem, as Waybar's tray showed them
// (items that report themselves passive are hidden).
//
//   left click      activate the item (an item that only has a menu opens it)
//   right click     the item's context menu, in the tray menu drop-down below
//   middle click    secondary activate
//   wheel           scroll, for items that use it (volume, ...)
//
// The menu is drawn by the shell (TrayMenuView), not by a platform menu, so it
// wears the palette and the glass of the bar. One drop-down serves all icons: it
// opens beneath the icon that was clicked, which keeps the plate and the underline
// of an open drop-down while its menu is up. An icon that needs attention sits on an
// urgent-tinted plate.
BarItem {
    id: root

    interactive: false
    plate: false
    paddingLeft: Theme.pad / 2
    paddingRight: Theme.pad / 2

    visible: SystemTray.items.values.some(item => item.status !== Status.Passive)

    // The icon under the pointer, or null.
    property Item hoveredIcon: null

    tooltipOwner: hoveredIcon !== null ? hoveredIcon : root
    tooltipWanted: hoveredIcon !== null
    tooltip: hoveredIcon !== null ? hoveredIcon.tipText : ""

    // Opens the menu of `icon`'s item beneath it, or closes it when it is open for that icon.
    function toggleMenu(icon: Item): void {
        if (menu.opened && menu.trayItem === icon.item) {
            menu.close();
            return;
        }
        menu.trayItem = icon.item;
        menu.anchorItem = icon;
        menu.open();
    }

    DropDown {
        id: menu

        // The item whose menu is shown.
        property var trayItem: null

        name: "traymenu"
        // Until an icon is clicked (opened by IPC) the menu hangs from the tray.
        anchorItem: root
        implicitWidth: view.implicitWidth
        implicitHeight: view.implicitHeight
        focusItem: view

        // Opened by IPC without a click: the first item with a menu.
        onOpenedChanged: {
            if (opened && trayItem === null) {
                const items = SystemTray.items.values;
                for (let i = 0; i < items.length; ++i) {
                    if (items[i].hasMenu) {
                        trayItem = items[i];
                        break;
                    }
                }
            }
        }

        TrayMenuView {
            id: view

            anchors.fill: parent
            trayItem: menu.trayItem
            opened: menu.opened
            onCloseRequested: menu.close()
        }
    }

    Row {
        spacing: 2

        Repeater {
            model: SystemTray.items

            delegate: Item {
                id: icon

                required property var modelData

                readonly property var item: icon.modelData
                readonly property bool shown: icon.modelData.status !== Status.Passive
                readonly property bool attention: icon.modelData.status === Status.NeedsAttention
                // The icon's menu is open.
                readonly property bool menuOpen: menu.opened && menu.trayItem === icon.modelData
                readonly property string tipText: icon.modelData.tooltipTitle !== "" ? icon.modelData.tooltipTitle
                    : icon.modelData.title !== "" ? icon.modelData.title
                    : icon.modelData.id

                visible: shown
                width: shown ? 16 + 2 * Theme.pad : 0
                height: Theme.barHeight

                BarPlate {
                    anchors.fill: parent
                    visible: !icon.attention
                    hovered: iconMouse.containsMouse
                    active: icon.menuOpen
                }

                // Needs attention: the same plate in urgent.
                CutShape {
                    y: 7
                    width: parent.width
                    height: Theme.barHeight - 14
                    visible: icon.attention
                    stair: true
                    cut: 6
                    steps: 2
                    cutTopLeft: true
                    cutTopRight: false
                    cutBottomRight: false
                    cutBottomLeft: false
                    fillColor: Theme.urg14
                }

                Rectangle {
                    x: 6
                    y: Theme.barHeight - 2
                    width: parent.width - 12
                    height: 2
                    visible: icon.attention
                    color: Theme.urgent
                    opacity: 0.9
                }

                Image {
                    id: picture

                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    source: icon.modelData.icon
                    sourceSize.width: 16
                    sourceSize.height: 16
                    smooth: false
                    opacity: iconMouse.containsMouse || icon.menuOpen ? 1 : 0.86
                }

                // An item without a usable icon shows its initial.
                RoleText {
                    anchors.centerIn: parent
                    visible: picture.status !== Image.Ready
                    role: "label"
                    text: icon.tipText.charAt(0).toUpperCase()
                    color: iconMouse.containsMouse ? Theme.accT : Theme.fg2
                }

                MouseArea {
                    id: iconMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    cursorShape: Qt.PointingHandCursor

                    onContainsMouseChanged: {
                        if (containsMouse)
                            root.hoveredIcon = icon;
                        else if (root.hoveredIcon === icon)
                            root.hoveredIcon = null;
                    }

                    onClicked: event => {
                        if (event.button === Qt.RightButton) {
                            if (icon.modelData.hasMenu)
                                root.toggleMenu(icon);
                        } else if (event.button === Qt.MiddleButton) {
                            icon.modelData.secondaryActivate();
                        } else if (icon.modelData.onlyMenu && icon.modelData.hasMenu) {
                            root.toggleMenu(icon);
                        } else {
                            icon.modelData.activate();
                        }
                    }

                    onWheel: event => {
                        const horizontal = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y);
                        icon.modelData.scroll(horizontal ? event.angleDelta.x : event.angleDelta.y, horizontal);
                    }
                }
            }
        }
    }
}
