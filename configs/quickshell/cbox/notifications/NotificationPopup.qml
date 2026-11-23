pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "Age.js" as Age
import qs
import qs.crt
import qs.deco

// One popup: a free-floating piece of glass at elevation 3, lit on its left edge
// (the r3 mockup, panel-*.png). Normal and low urgency take the one secondary line,
// low drawn quieter; critical takes the primary pair in the urgent colour over an
// urgent-tinted glass and a small mark. Application name in capitals, the title, the
// body, the time and the action buttons (the first is the primary one).
//
// A click runs the default action (if the sender offered one and still waits)
// and closes the notification; a right click closes it; the close glyph that
// replaces the time while the pointer is on the popup closes it; the action buttons
// run their action. Hovering holds the timeout. A popup takes no keyboard focus:
// nothing in it is focusable and its window asks for none.
//
// Motion: it slides in from the right a short way while it fades in, and leaves
// faster; the room it took is given back afterwards. It sits in the CRT wrapper (the
// stepped look, off by default), which is kept mapped until the eased exit is over.
Item {
    id: root

    required property var entry

    readonly property bool critical: entry.urgency === NotificationUrgency.Critical
    readonly property bool low: entry.urgency === NotificationUrgency.Low

    // The sheet's inner margin, and the two lines of rhythm.
    readonly property int pad: 26

    // The popup is wanted on screen.
    readonly property bool wanted: entry.popup === "shown"

    // 0..1: faded and slid in. `slot` is the share of its height the popup holds in the stack.
    property real presence: 0
    property real slot: 0
    // Still on screen: wanted, or on its way out.
    readonly property bool present: wanted || slot > 0

    property real now: Date.now()

    // The glass never gets thinner than this while the content fades: the compositor only
    // blurs pixels above Theme.blurAlphaThreshold, so a fainter sheet would show the window
    // unblurred and pop to blurred in the middle of the fade. The glass itself goes only
    // with the room it held (`slot`), as the popup leaves.
    readonly property real glassFloor: Math.min(1, Theme.blurAlphaThreshold / Theme.glassPopupAlpha + 0.02)

    width: 440
    height: Math.round(sheet.height * slot)

    // The slot is freed once the exit is over and the popup is not wanted again.
    function _released(): void {
        if (!crt.alive && !root.present) {
            root.entry.drawn = false;
            NotificationCenter.releaseSlot(root.entry);
        }
    }

    function _appear(): void {
        leave.stop();
        arrive.restart();
    }

    function _vanish(): void {
        arrive.stop();
        leave.restart();
    }

    onWantedChanged: wanted ? _appear() : _vanish()

    Component.onCompleted: {
        entry.drawn = true;
        if (wanted)
            _appear();
    }

    SequentialAnimation {
        id: arrive

        PropertyAction {
            target: root
            property: "slot"
            value: 1
        }

        NumberAnimation {
            target: root
            property: "presence"
            to: 1
            duration: Theme.durSlow
            easing.type: Theme.easeOut
        }
    }

    SequentialAnimation {
        id: leave

        NumberAnimation {
            target: root
            property: "presence"
            to: 0
            duration: Theme.durBase
            easing.type: Theme.easeOut
        }

        NumberAnimation {
            target: root
            property: "slot"
            to: 0
            duration: Theme.durFast
            easing.type: Theme.easeInOut
        }
    }

    Timer {
        interval: 15000
        repeat: true
        running: root.wanted
        onTriggered: root.now = Date.now()
    }

    CrtSurface {
        id: crt

        width: root.width
        height: sheet.height
        shown: root.present
        animateInitial: true
        grid: true

        onAliveChanged: root._released()

        Item {
            id: motion

            width: crt.width
            height: crt.height
            x: Math.round((1 - root.presence) * 24)

            GlassSheet {
                id: sheet

                width: motion.width
                height: body.y + body.height + (actions.visible ? 22 : 20)
                opacity: (root.glassFloor + (1 - root.glassFloor) * root.presence) * root.slot
                elevation: 3
                tint: root.critical ? Theme.glassCritical : Theme.glassPopup
                frame: root.critical ? "primary" : "secondary"
                lit: "left"
                // Low urgency is lit on the left too, but dimmer.
                litColor: root.low ? Theme.mix(Theme.lit, 0.5, Theme.edge) : Theme.lit
                accentColor: Theme.urgent
                dimColor: Theme.alpha(Theme.urgent, 0.55)
            }

            // Under the content: the buttons and links in it take their own clicks.
            MouseArea {
                anchors.fill: sheet
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: event => {
                    if (event.button === Qt.RightButton)
                        NotificationCenter.dismissPopup(root.entry);
                    else
                        NotificationCenter.activatePopup(root.entry);
                }
            }

            // Hovering holds the timeout, whichever child the pointer is over.
            HoverHandler {
                onHoveredChanged: root.entry.hovered = hovered
            }

            Item {
                id: content

                anchors.fill: sheet
                opacity: root.presence

                Column {
                    id: body

                    x: root.pad
                    y: 20
                    width: content.width - 2 * root.pad
                    spacing: 11

                    // Application, and the time (the close glyph while the pointer is on the popup).
                    Item {
                        id: head

                        width: body.width
                        height: root.critical ? 20 : 16

                        CutShape {
                            id: mark

                            visible: root.critical
                            width: 20
                            height: 20
                            stair: true
                            cut: 4
                            steps: 1
                            fillColor: Theme.urgent

                            RoleText {
                                x: Math.round((mark.width - inkWidth) / 2)
                                y: Math.round((mark.height - implicitHeight) / 2)
                                role: "label"
                                text: "!"
                                color: Theme.fg
                            }
                        }

                        RoleText {
                            id: app

                            x: root.critical ? 32 : 0
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: 2
                            width: Math.min(implicitWidth, head.width - x - when.width - 16)
                            role: "label"
                            text: root.entry.appName
                            color: root.critical ? Theme.urgT : (root.low ? Theme.mutedT : Theme.accT)
                            elide: Text.ElideRight
                        }

                        RoleText {
                            id: when

                            anchors.right: parent.right
                            anchors.rightMargin: 1
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: 2
                            role: "note"
                            text: Age.ago(root.now, root.entry.time)
                            color: Theme.fg2
                            opacity: root.entry.hovered ? 0 : 1

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.durFast
                                    easing.type: Theme.easeOut
                                }
                            }
                        }

                        Item {
                            id: closer

                            // The glyph's ink ends where the time's does.
                            anchors.right: parent.right
                            anchors.rightMargin: -5
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24
                            height: 24
                            opacity: root.entry.hovered ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.durFast
                                    easing.type: Theme.easeOut
                                }
                            }

                            RoleText {
                                anchors.centerIn: parent
                                role: "icon"
                                font.pixelSize: 12
                                text: "\uf00d"
                                color: closeMouse.containsMouse ? Theme.fg : Theme.fg2
                            }

                            MouseArea {
                                id: closeMouse

                                anchors.fill: parent
                                enabled: root.entry.hovered
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NotificationCenter.dismissPopup(root.entry)
                            }
                        }
                    }

                    // The picture, when there is one, then the title and the text.
                    Row {
                        width: body.width
                        spacing: picture.visible ? 14 : 0

                        NotificationImage {
                            id: picture

                            entry: root.entry
                            size: 40
                        }

                        Column {
                            width: body.width - picture.width - parent.spacing
                            spacing: 8

                            RoleText {
                                width: parent.width
                                role: "title"
                                text: root.entry.summary
                                color: root.low ? Theme.fg2 : Theme.fg
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }

                            RoleText {
                                visible: root.entry.body !== ""
                                width: parent.width
                                role: "note"
                                text: root.entry.body
                                textFormat: Text.StyledText
                                color: root.low ? Theme.mutedT : Theme.fg2
                                linkColor: Theme.accT
                                wrapMode: Text.Wrap
                                maximumLineCount: 6
                                elide: Text.ElideRight
                                onLinkActivated: link => Quickshell.execDetached(["xdg-open", link])
                            }
                        }
                    }

                    // A sender's progress hint: the slider's track and bar, nothing to move.
                    Item {
                        visible: root.entry.progress >= 0
                        width: body.width
                        height: 8

                        Rectangle {
                            y: 3
                            width: parent.width
                            height: 1
                            color: Theme.edge
                        }

                        Rectangle {
                            y: 2
                            width: Math.round(parent.width * Math.max(0, root.entry.progress) / 100)
                            height: 4
                            color: root.critical ? Theme.urgent : Theme.accent
                        }
                    }

                    NotificationActions {
                        id: actions

                        width: body.width
                        topPadding: 10
                        danger: root.critical
                        entry: root.entry
                        onTriggered: identifier => NotificationCenter.invokeAction(root.entry, identifier)
                    }
                }
            }
        }
    }
}
