pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.crt
import qs.panel

// The tooltip of a bar item (BarItem makes one): a small popup beneath `owner`,
// shown after the pointer rested on it for `delay` ms, in the CRT surface like
// every other surface (warms up when shown, ghosts out when hidden).
PopupWindow {
    id: root

    // The item the popup hangs beneath.
    property Item owner: null
    property string text: ""
    // The pointer is on the owner and nothing else is in the way.
    property bool wanted: false
    property int delay: 450

    property bool armed: false
    // The text last shown, so a ghost keeps its words when `text` empties.
    property string _shownText: ""

    onWantedChanged: {
        if (wanted) {
            arm.restart();
        } else {
            arm.stop();
            armed = false;
        }
    }

    onTextChanged: {
        if (text !== "")
            _shownText = text;
    }

    onOwnerChanged: {
        if (visible)
            anchor.updateAnchor();
    }

    Timer {
        id: arm
        interval: root.delay
        onTriggered: root.armed = root.wanted
    }

    visible: (armed && owner !== null) || crt.alive
    anchor.item: root.owner
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    anchor.adjustment: PopupAdjustment.SlideX
    implicitWidth: label.implicitWidth + 2 * (Theme.pad + Theme.border)
    implicitHeight: label.implicitHeight + 2 * (Theme.pad / 2 + Theme.border)
    color: "transparent"

    CrtSurface {
        id: crt

        anchors.fill: parent
        shown: root.armed && root.owner !== null

        Rectangle {
            anchors.fill: parent
            color: Theme.bg
            border.width: Theme.border
            border.color: Theme.accentDim
        }

        PixelText {
            id: label
            anchors.centerIn: parent
            text: root.text !== "" ? root.text : root._shownText
        }
    }
}
