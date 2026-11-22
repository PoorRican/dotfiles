pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.panel

// The indicator of one agent: its initials and a glyph for what it is doing. It
// reads only AgentSession members (state, errorText, approvalRequests,
// questions, label), so it works for any adapter.
//
//   idle      a dot: ready (filled), connecting (hollow), stopped (small)
//   working   a spinner, accent
//   error     "!" on the urgent colour
//   waiting   "?" on the accent colour, blinking: the agent asks for an approval
//             or has a question. Beats error and working: it needs the user.
Item {
    id: root

    // An AgentSession.
    property var session: null

    readonly property bool hovered: mouse.containsMouse

    readonly property bool waiting: session !== null && (session.approvalRequests.length > 0 || session.questions.length > 0)

    // "waiting" | "error" | "working" | "idle"
    readonly property string kind: session === null ? "idle"
        : waiting ? "waiting"
        : session.state === "error" ? "error"
        : session.state === "working" ? "working"
        : "idle"

    // "executive-assistant" -> "EA", "k-research-agent" -> "KRA".
    readonly property string initials: {
        const words = (session !== null ? session.label : "").split(/[^A-Za-z0-9]+/).filter(w => w !== "");
        return words.map(w => w.charAt(0)).join("").substring(0, 3).toUpperCase();
    }

    // What the pointer rests on: the full name, the state, and what is wanted.
    readonly property string tipText: {
        if (session === null)
            return "";
        const name = session.label !== "" ? session.label : session.agentId;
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

    property int tick: 0
    // Hard blink of the waiting state.
    property bool lit: true

    readonly property bool boxed: kind === "waiting" || kind === "error"

    readonly property string glyph: kind === "waiting" ? "?"
        : kind === "error" ? "!"
        : kind === "working" ? "|/-\\".charAt(tick % 4)
        : session !== null && session.state === "connecting" ? "\u25cb"
        : session !== null && session.state === "stopped" ? "\u00b7"
        : "\u25cf"

    readonly property color fill: kind === "waiting" ? (lit ? Theme.accent : "transparent")
        : kind === "error" ? Theme.urgent
        : "transparent"

    readonly property color tone: kind === "waiting" ? (lit ? Theme.bg : Theme.accent)
        : kind === "error" ? Theme.bg
        : kind === "working" ? Theme.accent
        : session !== null && session.state === "ready" ? Theme.accentDim
        : Theme.muted

    signal clicked

    implicitWidth: label.implicitWidth + Theme.pad
    // The bar's strip height; the Row it sits in takes its height from its children.
    height: Theme.barHeight - Theme.border

    Timer {
        running: root.kind === "working"
        interval: 120
        repeat: true
        onTriggered: root.tick += 1
    }

    Timer {
        running: root.kind === "waiting"
        interval: 500
        repeat: true
        onTriggered: root.lit = !root.lit
        onRunningChanged: root.lit = true
    }

    Rectangle {
        anchors.fill: parent
        anchors.topMargin: 3
        anchors.bottomMargin: 3
        color: root.boxed ? root.fill : (root.hovered ? Theme.bgAlt : "transparent")
        border.width: root.kind === "waiting" ? Theme.border : 0
        border.color: Theme.accent
    }

    PixelText {
        id: label

        anchors.centerIn: parent
        text: root.glyph + " " + root.initials
        color: root.hovered && !root.boxed ? Theme.fg : root.tone
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
