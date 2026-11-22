pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs
import qs.crt
import qs.panel

// One popup, in the CRT surface: it warms up when it appears and ghosts out when
// it goes. Dressed by urgency as the old dunst was: an accent frame for normal,
// a dimmed one for low, the urgent colour for critical.
//
// A click runs the default action (if the sender offered one and still waits)
// and closes the notification; a right click closes it; the "x" closes it; the
// action buttons run their action. Hovering holds the timeout. A popup takes no
// keyboard focus: nothing in it is focusable and its window asks for none.
Item {
    id: root

    required property var entry

    readonly property color frame: entry.urgency === NotificationUrgency.Critical ? Theme.urgent
        : entry.urgency === NotificationUrgency.Low ? Theme.edge : Theme.accent
    readonly property color ink: entry.urgency === NotificationUrgency.Low ? Theme.muted : Theme.fg

    readonly property int pad: Theme.pad + 2

    width: 380
    height: card.height

    // The slot is freed once the ghost is gone and the popup is not wanted.
    function _released(): void {
        if (!crt.alive && root.entry.popup !== "shown") {
            root.entry.drawn = false;
            NotificationCenter.releaseSlot(root.entry);
        }
    }

    Component.onCompleted: entry.drawn = true

    CrtSurface {
        id: crt

        width: root.width
        height: card.height
        shown: root.entry.popup === "shown"
        animateInitial: true
        grid: true

        onAliveChanged: root._released()

        Rectangle {
            id: card

            width: crt.width
            height: content.height + 2 * root.pad
            color: Theme.bg
            border.width: Theme.border
            border.color: root.frame

            // Under the content: the buttons and links in it take their own clicks.
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onContainsMouseChanged: root.entry.hovered = containsMouse
                onClicked: event => {
                    if (event.button === Qt.RightButton)
                        NotificationCenter.dismissPopup(root.entry);
                    else
                        NotificationCenter.activatePopup(root.entry);
                }
            }

            Item {
                id: content

                x: root.pad
                y: root.pad
                width: card.width - 2 * root.pad
                height: Math.max(picture.height, column.height)

                NotificationImage {
                    id: picture

                    entry: root.entry
                    size: 32
                }

                Column {
                    id: column

                    anchors.left: picture.right
                    anchors.leftMargin: picture.visible ? root.pad : 0
                    anchors.right: parent.right
                    spacing: Theme.pad / 2

                    PixelText {
                        width: parent.width - close.width - Theme.pad / 2
                        text: root.entry.summary
                        color: root.ink
                        font.bold: true
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    PixelText {
                        visible: root.entry.body !== ""
                        width: parent.width
                        text: root.entry.body
                        textFormat: Text.StyledText
                        color: root.ink
                        linkColor: Theme.accent
                        wrapMode: Text.Wrap
                        maximumLineCount: 6
                        elide: Text.ElideRight
                        onLinkActivated: link => Quickshell.execDetached(["xdg-open", link])
                    }

                    Rectangle {
                        visible: root.entry.progress >= 0
                        width: parent.width
                        height: Theme.pad
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.edge

                        Rectangle {
                            x: 1
                            y: 1
                            width: Math.round((parent.width - 2) * Math.max(0, root.entry.progress) / 100)
                            height: parent.height - 2
                            color: root.frame
                        }
                    }

                    NotificationActions {
                        width: parent.width
                        entry: root.entry
                        onTriggered: identifier => NotificationCenter.invokeAction(root.entry, identifier)
                    }
                }

                PixelButton {
                    id: close

                    anchors.top: parent.top
                    anchors.right: parent.right
                    width: Theme.fontSize + Theme.pad
                    height: Theme.fontSize + Theme.pad
                    label: "x"
                    onClicked: NotificationCenter.dismissPopup(root.entry)
                }
            }
        }
    }
}
