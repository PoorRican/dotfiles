pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.deco

// The indicator of one agent: its name and a mark for what it is doing. It reads
// only AgentSession members (state, errorText, approvalRequests, questions, label),
// so it works for any adapter. The state is the mark and the frame, never a word:
//
//   ready          a hollow dimmed-accent diamond, no frame
//   working        three rising accent diamonds in a stair-cut frame, accentDim line
//   starting       a hollow diamond in quiet text that breathes (the session is
//                  connecting), no frame
//   needs you      a solid accent diamond in an accent-lined frame that breathes: the
//                  agent asks for an approval or has a question. Beats error and
//                  working: it needs the user
//   error          a solid urgent diamond in an urgent-lined, urgent-tinted frame
//   stopped        a small solid diamond in quiet text, the name quiet too, no frame
//
// Hover is a faint accent plate under any of them that has no frame of its own.
Item {
    id: root

    // An AgentSession.
    property var session: null

    readonly property bool hovered: mouse.containsMouse

    readonly property bool waiting: session !== null && (session.approvalRequests.length > 0 || session.questions.length > 0)

    // "waiting" | "error" | "working" | "starting" | "ready" | "stopped"
    readonly property string kind: session === null ? "stopped"
        : waiting ? "waiting"
        : session.state === "error" ? "error"
        : session.state === "working" ? "working"
        : session.state === "connecting" ? "starting"
        : session.state === "ready" ? "ready"
        : "stopped"

    readonly property string agentName: session !== null ? (session.label !== "" ? session.label : session.agentId) : ""

    // What the pointer rests on: the full name, the state, and what is wanted.
    readonly property string tipText: {
        if (session === null)
            return "";
        const name = agentName;
        if (kind === "waiting") {
            const approval = session.approvalRequests.length > 0 ? session.approvalRequests[0] : null;
            const detail = approval !== null ? approval.title
                : (session.questions[0].items && session.questions[0].items.length > 0 ? session.questions[0].items[0].text : "");
            return name + ": waiting for you\n" + (approval !== null ? "approval: " : "question: ") + detail;
        }
        if (kind === "error")
            return name + ": error\n" + session.errorText;
        if (kind === "working")
            return name + ": working";
        return name + ": " + (session.state === "ready" ? "idle" : session.state);
    }

    // The frame: only the three states that want to be seen have one.
    readonly property bool framed: kind === "working" || kind === "waiting" || kind === "error"
    readonly property color frameFill: kind === "waiting" ? Theme.acc16 : (kind === "error" ? Theme.urg14 : Theme.acc10)
    readonly property color frameLine: kind === "waiting" ? Theme.accent : (kind === "error" ? Theme.urgent : Theme.accentDim)

    readonly property string markKind: kind === "working" ? "rising" : (kind === "ready" || kind === "starting" ? "hollow" : "solid")
    readonly property color markColor: kind === "working" || kind === "waiting" ? Theme.accent
        : kind === "error" ? Theme.urgent
        : kind === "ready" ? Theme.accentDim
        : Theme.mutedT
    readonly property real markSize: kind === "stopped" ? 5 : (kind === "waiting" || kind === "error" ? 9 : (kind === "ready" || kind === "starting" ? 9 : 8))

    readonly property color nameColor: kind === "stopped" ? Theme.mutedT
        : kind === "starting" ? Theme.fg2
        : kind === "error" ? Theme.urgT
        : Theme.fg

    // 0..1 breath of the states that wait for something.
    property real breath: 1

    SequentialAnimation on breath {
        running: (root.kind === "waiting" || root.kind === "starting") && !Theme.crt
        loops: Animation.Infinite
        onRunningChanged: {
            if (!running)
                root.breath = 1;
        }

        NumberAnimation {
            to: root.kind === "starting" ? 0.35 : 0.55
            duration: 900
            easing.type: Theme.easeInOut
        }

        NumberAnimation {
            to: 1
            duration: 900
            easing.type: Theme.easeInOut
        }
    }

    signal clicked

    // The most the chip may be wide (the bar item that knows the room sets it). The name is cut with "…" to fit; under the room
    // for a few letters it goes and the mark stays (the tooltip has the name).
    property real maxWidth: 100000
    readonly property real fullWidth: 13 + mark.implicitWidth + 11 + label.implicitWidth - label.tracking + 15
    readonly property bool compact: root.maxWidth < 13 + mark.implicitWidth + 11 + 48 + 15

    implicitWidth: root.compact ? 13 + mark.implicitWidth + 15 : Math.min(root.fullWidth, root.maxWidth)
    height: 30

    CutShape {
        anchors.fill: parent
        stair: true
        fillColor: root.framed ? root.frameFill : (root.hovered ? Theme.acc10 : "transparent")
        frame: root.framed ? "secondary" : "none"
        lineColor: root.frameLine
        opacity: root.kind === "waiting" ? root.breath : 1

        Behavior on fillColor {
            ColorAnimation {
                duration: Theme.durBase
                easing.type: Theme.easeOut
            }
        }
    }

    DiamondMark {
        id: mark

        x: 13
        y: Math.round((parent.height - height) / 2)
        kind: root.markKind
        size: root.markSize
        color: root.markColor
        opacity: root.kind === "starting" || root.kind === "waiting" ? root.breath : 1
    }

    // Starting: the hollow diamond with a small solid one in it, like a lit core.
    DiamondMark {
        x: mark.x + Math.round((mark.implicitWidth - width) / 2)
        y: mark.y + Math.round((mark.height - height) / 2)
        visible: root.kind === "starting"
        kind: "solid"
        size: 5
        color: root.markColor
        opacity: root.breath
    }

    RoleText {
        id: label

        x: 13 + mark.implicitWidth + 11
        anchors.verticalCenter: parent.verticalCenter
        role: "label"
        font.letterSpacing: 2
        visible: !root.compact
        width: Math.max(0, root.width - label.x - 15 + label.tracking)
        elide: Text.ElideRight
        text: root.agentName
        color: root.hovered && !root.framed ? Theme.fg : root.nameColor
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
