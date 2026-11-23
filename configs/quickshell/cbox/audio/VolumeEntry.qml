import QtQuick
import qs
import qs.deco

// The volume of one device: a 40 px mute button with the speaker (or microphone)
// glyph, the slider and the percentage. Left/Right change the volume by 5 %, Enter
// or Space toggles mute, a click or a drag on the slider sets the volume, the wheel
// over it nudges it. Muted: the glyph loses its waves, the slider and the number go
// quiet.
AudioEntry {
    id: root

    // An AudioNode (the default output or input).
    property var device: null
    // The microphone's line: the glyph is a microphone instead of the speaker.
    property bool input: false

    readonly property real volume: device !== null ? device.volume : 0
    readonly property bool muted: device !== null && device.muted

    // The bar item's glyph logic: no waves when muted, one below half, two above;
    // for a microphone, struck through when muted.
    readonly property string glyph: input ? (muted ? "\uf131" : "\uf130") : (muted ? "\uf026" : (volume < 0.5 ? "\uf027" : "\uf028"))

    function nudge(direction: int): void {
        if (device !== null)
            device.setVolume(Math.max(0, Math.min(1, Math.round(volume * 20 + direction) / 20)));
    }

    onAdjusted: direction => nudge(direction)
    onActivated: if (device !== null) device.toggleMuted()

    // The mute button: a stair-cut outline in accentDim around the glyph.
    Item {
        id: muteButton

        x: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 40
        height: 40

        CutShape {
            anchors.fill: parent
            stair: true
            fillColor: muteMouse.pressed ? Theme.acc28 : (muteMouse.containsMouse ? Theme.acc16 : "transparent")
            frame: "secondary"
            lineColor: Theme.accentDim
        }

        Icon {
            anchors.centerIn: parent
            glyph: root.glyph
            size: 17
            color: root.muted ? Theme.mutedT : Theme.fg
        }

        MouseArea {
            id: muteMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (root.device !== null) root.device.toggleMuted()
        }
    }

    // The slider's track starts 24 px right of the button and ends 44 px short of
    // the number; the thumb overhangs the track by 11 px at each end.
    Slider {
        id: slider

        x: 61
        anchors.verticalCenter: parent.verticalCenter
        width: 292
        value: Math.min(1, root.volume)
        stepSize: 0.05
        live: !root.muted
        onMoved: value => {
            if (root.device !== null)
                root.device.setVolume(value);
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => root.nudge(event.angleDelta.y > 0 ? 1 : -1)
        }
    }

    RoleText {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 44
        horizontalAlignment: Text.AlignRight
        role: "value"
        text: Math.round(root.volume * 100) + "%"
        color: root.muted ? Theme.mutedT : Theme.accT
    }
}
