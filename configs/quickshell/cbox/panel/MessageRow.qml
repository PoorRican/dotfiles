import QtQuick
import qs
import qs.deco

// One transcript row. `kind` picks the look:
//   user     accent bar, raised background
//   agent    plain text, rendered as Markdown
//   thought  muted, folded to one line until clicked
//   tool     status-coloured bar, title + status, details when unfolded
//   notice   centred, dim
// Text is selectable (mouse) so it can be copied.
Item {
    id: row

    // Transcript roles; `body` is the `text` role (Item has no `text`, but the
    // delegate in AgentTab maps it explicitly).
    required property string kind
    required property string title
    required property string status
    property string body: ""
    property bool expanded: false

    readonly property bool foldable: kind === "thought" || kind === "tool"
    readonly property bool showBody: foldable ? expanded && body !== "" : body !== ""

    readonly property color statusColor: status === "failed" ? Theme.urgent
        : status === "completed" ? Theme.accentDim
        : Theme.muted

    readonly property color barColor: kind === "user" ? Theme.accent
        : kind === "thought" ? Theme.edge
        : kind === "tool" ? statusColor
        : "transparent"

    readonly property color bodyColor: kind === "thought" ? Theme.muted
        : kind === "tool" ? Theme.muted
        : kind === "notice" ? Theme.accentDim
        : Theme.fg

    readonly property int vpad: Math.round(Theme.pad / 2)
    readonly property int inset: Theme.border * 2 + Theme.pad

    function firstLine(text: string): string {
        const i = text.indexOf("\n");
        return (i < 0 ? text : text.substring(0, i)).trim();
    }

    implicitHeight: box.height
    height: implicitHeight

    Rectangle {
        id: box

        width: row.width
        height: content.height + 2 * row.vpad
        color: row.kind === "user" ? Theme.bgAlt : "transparent"

        Rectangle {
            visible: row.kind === "user" || row.kind === "thought" || row.kind === "tool"
            width: Theme.border
            height: parent.height
            color: row.barColor
        }

        Column {
            id: content

            x: row.inset
            y: row.vpad
            width: box.width - row.inset - Theme.pad
            spacing: 2

            RoleText {
                visible: row.kind === "thought"
                width: content.width
                elide: Text.ElideRight
                color: Theme.muted
                font.italic: true
                text: (row.expanded ? "\u25be " : "\u25b8 ") + "thinking"
                    + (row.expanded ? "" : "  " + row.firstLine(row.body))
            }

            Item {
                visible: row.kind === "tool"
                width: content.width
                height: toolTitle.implicitHeight

                RoleText {
                    id: toolTitle
                    anchors.left: parent.left
                    anchors.right: toolStatus.left
                    anchors.rightMargin: Theme.pad
                    elide: Text.ElideRight
                    color: Theme.fg
                    text: (row.expanded ? "\u25be " : "\u25b8 ") + (row.title !== "" ? row.title : "tool")
                }

                RoleText {
                    id: toolStatus
                    anchors.right: parent.right
                    color: row.statusColor
                    text: row.status
                }
            }

            TextEdit {
                id: bodyText

                visible: row.showBody
                width: content.width
                readOnly: true
                selectByMouse: true
                persistentSelection: true
                wrapMode: TextEdit.Wrap
                color: row.bodyColor
                selectionColor: Theme.accentDim
                selectedTextColor: Theme.bg
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                font.italic: row.kind === "thought"
                font.hintingPreference: Font.PreferFullHinting
                renderType: TextEdit.NativeRendering
                horizontalAlignment: row.kind === "notice" ? TextEdit.AlignHCenter : TextEdit.AlignLeft
                textFormat: row.kind === "agent" ? TextEdit.MarkdownText : TextEdit.PlainText
                text: row.body

                onLinkActivated: link => Qt.openUrlExternally(link)
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: row.foldable
            cursorShape: Qt.PointingHandCursor
            // Below the text so a drag selection inside an unfolded body still works.
            z: -1
            onClicked: row.expanded = !row.expanded
        }
    }
}
