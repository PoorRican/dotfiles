pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.audio
import qs.bar
import qs.dropdown
import qs.deco

// Shown only while an application holds a microphone or a video source open: the
// microphone glyph and/or the camera glyph, in the urgent colour, with the
// application's name (or the number of applications), on an urgent-tinted plate so
// that it cannot be missed. The tooltip and the drop-down (IPC name `capture`) list
// who holds what.
//
// What counts: an application's PipeWire capture stream whose link to its source
// is carrying data (Audio.holders). A muted microphone can still be held open, so
// the mute is a separate line, never a reason to hide the item. What it cannot
// see is said in the drop-down: an application that opens a camera or a sound card
// device by itself, outside PipeWire.
BarItem {
    id: root

    readonly property var holders: Audio.holders

    // The applications, each once.
    readonly property var apps: {
        const names = [];
        for (const holder of holders) {
            if (names.indexOf(holder.app) < 0)
                names.push(holder.app);
        }
        return names;
    }

    visible: Audio.capturing
    textColor: Theme.urgT

    function shorten(name: string): string {
        return name.length > 16 ? name.substring(0, 15) + "\u2026" : name;
    }

    tooltip: {
        let lines = ["in use now:"];
        for (const holder of holders) {
            lines.push(holder.app + ": " + (holder.what === "screen" ? "screen share" : holder.what)
                + (holder.from !== "" ? " (" + holder.from + (holder.what === "microphone" && holder.muted ? ", muted" : "") + ")" : ""));
        }
        if (Audio.hasInput)
            lines.push("microphone switch: " + (Audio.inputMuted ? "muted (still held open)" : "live"));
        lines.push("not seen: a camera or sound card opened\ndirectly, outside PipeWire");
        return lines.join("\n");
    }

    // The words after the glyphs: the application, or how many.
    readonly property string summary: apps.length === 1 ? shorten(apps[0]) : apps.length + " apps"

    // The urgent plate under the item; the plate of hover and of an open drop-down is
    // BarPlate's, over it.
    underlay: CutShape {
        y: 7
        width: root.width
        height: Theme.barHeight - 14
        stair: true
        cut: 6
        steps: 2
        cutTopLeft: true
        cutTopRight: false
        cutBottomRight: false
        cutBottomLeft: false
        fillColor: Theme.urg14
    }

    Icon {
        anchors.verticalCenter: parent.verticalCenter
        visible: Audio.micInUse
        glyph: "\uf130"
        color: Theme.urgT
    }

    Icon {
        anchors.verticalCenter: parent.verticalCenter
        visible: Audio.videoInUse
        glyph: "\uf03d"
        color: Theme.urgT
    }

    RoleText {
        anchors.verticalCenter: parent.verticalCenter
        role: "value"
        text: root.summary
        color: Theme.fg
    }

    dropDown: DropDown {
        id: panel

        name: "capture"
        implicitWidth: content.implicitWidth
        implicitHeight: content.implicitHeight
        focusItem: content

        CapturePanel {
            id: content

            anchors.fill: parent
        }
    }
}
