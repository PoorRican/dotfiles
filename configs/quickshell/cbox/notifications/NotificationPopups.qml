pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../deco/geometry.mjs" as Geo
import qs
import qs.deco
import qs.dropdown

// The popups: a layer-shell window at the top right, under the bar, with the
// popups stacked in it (NotificationCenter.slots; at most five at once, the rest
// wait and show as "+N waiting"). The window is unmapped when nothing shows and
// never takes keyboard focus; only the popups themselves take pointer input (its
// input region is the stack), so the transparent room for their shadows lets every
// click through. shell.qml instantiates it; instantiating it starts the notification
// daemon.
//
// The window is larger than the popups by the shadow's reach on the left and at the
// bottom; on the right it ends at the screen edge (the 28 px gap is room enough for
// what the shadow shows there), and on top at the bar's lower edge. It grows with
// the stack and keeps its size while anything shows, so a popup leaving does not
// resize the surface under the popups that stay.
PanelWindow {
    id: root

    // The popup's width and its distance from the right screen edge; 14 px below the
    // bar when the bar is on the screen (docked, or drawn over a fullscreen window
    // while the pointer asks for it), as far from the top as from the right edge when
    // it is not.
    readonly property int popupWidth: 440
    readonly property int edgeGap: 28
    readonly property int barGap: 14
    readonly property int stackGap: 14

    readonly property var elevation: Theme.elevation(3)
    readonly property var reach: Geo.shadowReach(elevation.blur, elevation.dx, elevation.dy)
    readonly property int baseInset: BarState.shown ? barGap : edgeGap

    // A drop-down that reaches into the stack's column (the audio, settings, drawer and tray panels hang at the right) lives in the
    // bar's window, which is on the Top layer while the bar is docked: below this Overlay window, so the stack would cover it. The
    // stack steps down to below the open sheet instead, and back up when it closes. It moves with its own animation, the same
    // length and easing as the sheet's roll: following the sheet's animated edge from here froze the stack at its first frame
    // about half the time the audio panel (which animates all the time) was opened (measured on the rig).
    readonly property var sheet: DropDowns.current !== "" ? DropDowns.drawn : null
    readonly property bool sheetInTheWay: root.sheet !== null && Desktop.screen !== null
        && root.sheet.sheetX + root.sheet.sheetWidth > Desktop.screen.width - edgeGap - popupWidth
    readonly property int topInset: root.sheetInTheWay ? Math.max(root.baseInset, root.sheet.sheetY + root.sheet.sheetHeight - Theme.barHeight + barGap) : root.baseInset

    // The tallest the stack has been since the window was mapped. It is worked out from where the stack is going (`topInset`), not
    // from where it is on the way: a surface that is resized on every frame of the stack's move is a burden for the compositor.
    property int held: 0
    readonly property int needed: Math.ceil(root.topInset + stack.height + reach.bottom)

    onNeededChanged: {
        if (needed > held)
            held = needed;
    }

    onVisibleChanged: {
        if (!visible)
            held = 0;
    }

    screen: Desktop.screen
    visible: NotificationCenter.slots.length > 0
    anchors {
        top: true
        right: true
    }
    margins {
        top: BarState.shown ? Theme.barHeight : 0
    }
    implicitWidth: reach.left + popupWidth + edgeGap
    implicitHeight: Math.max(1, held)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {
        item: stack
    }

    WlrLayershell.namespace: "cbox-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Column {
        id: stack

        x: root.reach.left
        y: root.topInset
        width: root.popupWidth
        spacing: 0

        Behavior on y {
            NumberAnimation {
                duration: root.sheetInTheWay ? Theme.durSlow : Theme.durBase
                easing.type: root.sheetInTheWay ? Theme.easeOut : Theme.easeInOut
            }
        }

        Repeater {
            model: ScriptModel {
                values: NotificationCenter.slots
            }

            delegate: Item {
                id: slot

                required property var modelData

                width: root.popupWidth
                height: popup.height + (popup.height > 0 ? root.stackGap : 0)

                NotificationPopup {
                    id: popup

                    entry: slot.modelData
                    width: root.popupWidth
                }
            }
        }

        // The popups that did not fit.
        Item {
            visible: NotificationCenter.queue.length > 0
            width: root.popupWidth
            height: waiting.height

            GlassSheet {
                id: waiting

                anchors.right: parent.right
                width: count.implicitWidth + 36
                height: 30
                elevation: 3
                cut: Theme.cutSmall
                lit: "left"

                RoleText {
                    id: count

                    x: Math.round((waiting.width - inkWidth) / 2)
                    y: Math.round((waiting.height - implicitHeight) / 2)
                    role: "label"
                    text: "+" + NotificationCenter.queue.length + " waiting"
                    color: Theme.fg2
                }
            }
        }
    }
}
