pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.deco

// One transcript row. `kind` picks the look:
//   user     the ribbed gutter in muted, a YOU label, the text
//   agent    the gutter in accent, the agent's name as the label, the text rendered as Markdown
//   thought  a quiet THINKING row, folded to its first line until clicked
//   tool     a small notched card in the code role: the tool's name in accent, what it was
//            called on, and its state at the right (working mark, check, cross); the arguments
//            and result unfold below when clicked
//   notice   centred, quiet; one that reports a failure takes the urgent gutter and an ERROR label
// The gutter is two 1 px rules 5 px apart, as the mockups ribbed it. Text is selectable
// (mouse) so it can be copied.
Item {
    id: row

    // Transcript roles; `body` is the `text` role (Item has no `text`, but the
    // delegate in AgentTab maps it explicitly).
    required property string kind
    required property string title
    required property string status
    property string body: ""
    property bool expanded: false

    // The agent's name, for its label.
    property string agentName: ""
    // Room above the row; the list decides (a run of tool calls sits closer together).
    property int topGap: 0
    // The turn is running and this is its last row.
    property bool active: false

    readonly property bool foldable: row.kind === "thought" || (row.kind === "tool" && row.body !== "")
    readonly property bool failedNotice: row.kind === "notice" && /^(error\b|the turn failed)/i.test(row.body)
    readonly property bool ribbed: row.kind === "user" || row.kind === "agent" || row.kind === "thought" || row.failedNotice

    // Tool title is "name: what"; the name is accent, the rest plain.
    readonly property int colon: row.title.indexOf(": ")
    readonly property string toolName: row.colon > 0 ? row.title.substring(0, row.colon) : (row.title !== "" ? row.title : "tool")
    readonly property string toolArg: row.colon > 0 ? row.title.substring(row.colon + 2) : ""
    readonly property bool failed: row.status === "failed"
    readonly property bool running: row.status === "in_progress"

    readonly property string labelText: row.kind === "user" ? "you"
        : row.kind === "agent" ? row.agentName
        : row.kind === "thought" ? "thinking"
        : row.failedNotice ? "error" : ""
    readonly property color labelColor: row.kind === "agent" ? Theme.accT
        : row.kind === "thought" ? Theme.mutedT
        : row.failedNotice ? Theme.urgT : Theme.fg2
    readonly property color ribColor: row.kind === "agent" ? Theme.alpha(Theme.accent, 0.95)
        : row.kind === "thought" ? Theme.alpha(Theme.edge, 0.9)
        : row.failedNotice ? Theme.alpha(Theme.urgent, 0.85)
        : Theme.alpha(Theme.muted, 0.75)

    // A TextEdit cannot recolour the links of its Markdown (they come out in the platform's blue, which
    // is unreadable on dark glass), so an agent's links are lifted out of the text: the text keeps
    // their labels, and each link is a line of its own below it, in accent, that opens when clicked.
    readonly property var parsed: {
        const links = [];
        if (row.kind !== "agent")
            return { text: row.body, links: links };
        let text = row.body.replace(/\[([^\]\n]+)\]\((\S+?)\)/g, (all, label, url) => {
            links.push({ label: label, url: url });
            return label;
        });
        text = text.replace(/<((?:https?|mailto):[^>\s]+)>/g, (all, url) => {
            links.push({ label: url, url: url });
            return "`" + url + "`";
        });
        return { text: text, links: links };
    }

    // The text column starts after the gutter.
    readonly property int inset: 26

    // A row that is added to the transcript eases in.
    ListView.onAdd: arrive.start()

    NumberAnimation {
        id: arrive

        target: row
        property: "opacity"
        from: 0
        to: 1
        duration: Theme.durBase
        easing.type: Theme.easeOut
    }

    implicitHeight: row.topGap + (row.kind === "tool" ? toolBlock.height : (row.ribbed ? textBlock.height : noticeBlock.height))
    height: row.implicitHeight

    // ---- user, agent, thought, error --------------------------------------------

    Item {
        id: textBlock

        visible: row.ribbed
        y: row.topGap
        width: row.width
        height: caption.implicitHeight + 11 + (row.kind === "thought" && !row.expanded ? foldedText.implicitHeight : bodyText.height)
            + (linkList.height > 0 ? linkList.height + 10 : 0)

        // The ribbed gutter.
        Rectangle {
            x: 0
            y: 3
            width: 1
            height: Math.max(0, textBlock.height - 6)
            color: row.ribColor
        }

        Rectangle {
            x: 5
            y: 3
            width: 1
            height: Math.max(0, textBlock.height - 6)
            color: row.ribColor
        }

        RoleText {
            id: caption

            x: row.inset
            role: "label"
            color: row.labelColor
            text: row.labelText
        }

        WorkingMark {
            x: row.inset + caption.implicitWidth + 12
            y: Math.round((caption.implicitHeight - height) / 2)
            size: 6
            color: Theme.accentDim
            visible: row.kind === "thought" && row.active
        }

        Icon {
            x: textBlock.width - width - 6
            y: Math.round((caption.implicitHeight - height) / 2)
            size: 14
            visible: row.kind === "thought"
            glyph: row.expanded ? "\uf106" : "\uf107"
            color: Theme.mutedT
        }

        // A folded thought: its first line.
        RoleText {
            id: foldedText

            x: row.inset
            y: caption.implicitHeight + 11
            width: textBlock.width - row.inset - 6
            visible: row.kind === "thought" && !row.expanded
            role: "note"
            font.italic: true
            elide: Text.ElideRight
            color: Theme.fg2
            text: row.body.indexOf("\n") < 0 ? row.body.trim() : row.body.substring(0, row.body.indexOf("\n")).trim()
        }

        ReadingText {
            id: bodyText

            x: row.inset
            y: caption.implicitHeight + 11
            width: textBlock.width - row.inset - 6
            visible: row.ribbed && !(row.kind === "thought" && !row.expanded)
            role: row.kind === "thought" ? "note" : "body"
            font.italic: row.kind === "thought"
            color: row.kind === "thought" ? Theme.fg2 : Theme.fg
            textFormat: row.kind === "agent" ? TextEdit.MarkdownText : TextEdit.PlainText
            text: row.parsed.text

            onLinkActivated: link => Qt.openUrlExternally(link)
        }

        // The agent's links.
        Column {
            id: linkList

            x: row.inset
            y: bodyText.y + bodyText.height + 10
            width: textBlock.width - row.inset - 6
            spacing: 4
            visible: row.kind === "agent"

            Repeater {
                model: row.parsed.links

                delegate: Item {
                    id: link

                    required property var modelData

                    width: linkList.width
                    height: linkLabel.implicitHeight + 2

                    Icon {
                        y: Math.round((link.height - height) / 2)
                        size: 12
                        glyph: "\uf08e"
                        color: linkMouse.containsMouse ? Theme.fg : Theme.accT
                    }

                    RoleText {
                        id: linkLabel

                        x: 20
                        width: parent.width - 20
                        role: "note"
                        elide: Text.ElideRight
                        color: linkMouse.containsMouse ? Theme.fg : Theme.accT
                        font.underline: linkMouse.containsMouse
                        text: link.modelData.label
                    }

                    MouseArea {
                        id: linkMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Qt.openUrlExternally(link.modelData.url)
                    }
                }
            }
        }

        // Below the text so that a drag selection in an unfolded thought still works.
        MouseArea {
            anchors.fill: parent
            enabled: row.kind === "thought"
            cursorShape: Qt.PointingHandCursor
            z: -1
            onClicked: row.expanded = !row.expanded
        }
    }

    // ---- tool call -----------------------------------------------------------------

    Item {
        id: toolBlock

        visible: row.kind === "tool"
        x: row.inset
        y: row.topGap
        width: row.width - row.inset
        height: 38 + (row.expanded && row.body !== "" ? toolBody.height + 22 : 0)

        CutShape {
            anchors.fill: parent
            cut: Theme.cutSmall
            fillColor: Theme.alpha(Theme.ink, 0.70)
            frame: "secondary"
            lineColor: row.failed ? Theme.mix(Theme.urgent, 0.6, Theme.edge)
                : toolMouse.containsMouse && row.foldable ? Theme.accentDim : Theme.edge
        }

        RoleText {
            id: toolName

            x: 16
            y: Math.round((38 - implicitHeight) / 2)
            color: row.failed ? Theme.urgT : Theme.accT
            text: row.toolName
        }

        RoleText {
            x: toolName.x + toolName.implicitWidth + 14
            y: toolName.y
            width: Math.max(0, toolState.x - 12 - x)
            elide: Text.ElideRight
            text: row.toolArg
        }

        // The state at the right, no words: the working mark, a check, a cross.
        Item {
            id: toolState

            x: toolBlock.width - 16 - width
            y: 0
            width: row.running ? mark.width : 14
            height: 38

            WorkingMark {
                id: mark

                anchors.verticalCenter: parent.verticalCenter
                visible: row.running
                size: 6
            }

            Icon {
                anchors.centerIn: parent
                visible: !row.running
                size: 14
                glyph: row.failed ? "\uf00d" : "\uf00c"
                color: row.failed ? Theme.urgT : Theme.accT
            }
        }

        Rectangle {
            visible: row.expanded && row.body !== ""
            x: 1
            y: 38
            width: toolBlock.width - 2
            height: 1
            color: Theme.alpha(Theme.edge, 0.7)
        }

        ReadingText {
            id: toolBody

            x: 16
            y: 38 + 11
            width: toolBlock.width - 32
            visible: row.expanded && row.body !== ""
            role: "code"
            color: Theme.fg2
            text: row.body
        }

        // Below the text so that a drag selection in the unfolded body still works.
        MouseArea {
            id: toolMouse

            anchors.fill: parent
            hoverEnabled: true
            enabled: row.foldable
            cursorShape: row.foldable ? Qt.PointingHandCursor : Qt.ArrowCursor
            z: -1
            onClicked: row.expanded = !row.expanded
        }
    }

    // ---- notice ----------------------------------------------------------------------

    Item {
        id: noticeBlock

        visible: row.kind === "notice" && !row.failedNotice
        y: row.topGap
        width: row.width
        height: noticeText.height

        ReadingText {
            id: noticeText

            width: noticeBlock.width
            role: "note"
            color: Theme.fg2
            horizontalAlignment: TextEdit.AlignHCenter
            text: row.body
        }
    }
}
