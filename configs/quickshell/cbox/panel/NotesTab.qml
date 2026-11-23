pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs
import qs.deco
import "NoteLinks.js" as NoteLinks

// The `today` tab: today's manual log, <Config.wikiDir>/Logs/YYYY-MM-DD.md,
// edited in Helix inside an embedded terminal, with a rendered Markdown preview. The
// terminal sits in a quiet frame (the secondary line on the recessed plane) in the same
// sheet as the agents' tabs, under a header that names the file.
//
// Humans own Logs/; agents write only to Logs/Automated Logs/. This tab opens
// files in Logs/ for editing through Helix and otherwise only reads (the
// preview); it never writes anything itself.
//
// Past midnight the tab keeps the file it has open and offers to switch to the
// new day's file (SWITCH) or to carry on (KEEP, asked again the next day).
//
// The terminal lives in NotesTerminal.qml, loaded through `editor`, so a missing
// qmltermwidget package shows a message here instead of breaking the shell.
//
// Keys (while this tab is current): Alt+V toggles the preview. In the preview:
// j/k and arrows scroll, Space/PageDown and PageUp page, g/G jump to top/end.
Item {
    id: root

    // Tab contract.
    property bool active: false
    function focusInput(): void {
        if (previewing)
            scroller.forceActiveFocus();
        else if (editor.item)
            editor.item.focusTerminal();
    }

    // ---- which file --------------------------------------------------------

    readonly property string wikiDir: Config.wikiDir.replace(/\/+$/, "")
    readonly property bool configured: wikiDir !== ""
    // Obsidian names a vault after its folder.
    readonly property string vault: Config.vaultName !== "" ? Config.vaultName : wikiDir.replace(/^.*\//, "")

    function dateNow(): string {
        return Qt.formatDate(new Date(), "yyyy-MM-dd");
    }

    function relPath(date: string): string {
        return "Logs/" + date + ".md";
    }

    function absPath(date: string): string {
        return wikiDir + "/" + relPath(date);
    }

    // Local date now, refreshed by `clock`.
    property string today: dateNow()
    // Local date of the file the editor is on.
    property string editedDate: dateNow()
    // A new day the user chose to ignore.
    property string keptDate: ""
    property bool previewing: false
    property bool launched: false

    readonly property bool editorRunning: editor.item ? editor.item.running : false
    readonly property bool editorStopped: editor.item ? editor.item.stopped : false
    readonly property bool newDayPending: editorRunning && editedDate !== today && keptDate !== today

    // ---- editor ------------------------------------------------------------

    function launchEditor(): void {
        if (!configured)
            return;
        launched = true;
        editor.active = false;
        editor.setSource(Qt.resolvedUrl("NotesTerminal.qml"), {
            program: Config.helixBin,
            workingDirectory: wikiDir,
            filePath: absPath(editedDate)
        });
        editor.active = true;
        Qt.callLater(focusInput);
    }

    // Helix exited: start it again on today's file.
    function restartEditor(): void {
        today = dateNow();
        editedDate = today;
        keptDate = "";
        launchEditor();
    }

    // Move the running editor to the new day's file. The old buffer stays open
    // in Helix, which auto-saves it.
    function switchToToday(): void {
        today = dateNow();
        editedDate = today;
        keptDate = "";
        if (!(editor.item && editor.item.openFile(absPath(today))))
            launchEditor();
    }

    function ensureEditor(): void {
        if (launched)
            return;
        editedDate = today;
        launchEditor();
    }

    function togglePreview(): void {
        previewing = !previewing;
        Qt.callLater(focusInput);
    }

    onActiveChanged: {
        if (!active)
            return;
        today = dateNow();
        ensureEditor();
        Qt.callLater(focusInput);
    }

    Component.onCompleted: {
        if (active)
            ensureEditor();
    }

    Timer {
        id: clock

        interval: 10000
        repeat: true
        running: true
        onTriggered: root.today = root.dateNow()
    }

    Shortcut {
        sequence: "Alt+V"
        enabled: root.active
        onActivated: root.togglePreview()
    }

    // ---- preview -----------------------------------------------------------

    property string noteText: ""
    property bool noteMissing: false

    readonly property string previewMarkdown: {
        if (noteMissing)
            return "*" + relPath(editedDate) + " does not exist yet. Save in the editor to create it.*";
        if (noteText.trim() === "")
            return "*(empty)*";
        return NoteLinks.renderMarkdown(noteText, vault, relPath(editedDate), String(Theme.accent));
    }

    function openLink(link: string): void {
        const target = NoteLinks.linkTarget(link);
        if (target !== "")
            Qt.openUrlExternally(target);
    }

    // Read only while the preview is shown; re-read whenever the file changes.
    FileView {
        id: noteFile

        path: root.previewing && root.configured ? root.absPath(root.editedDate) : ""
        watchChanges: true
        printErrors: false
        onFileChanged: noteFile.reload()
        onLoaded: {
            root.noteText = noteFile.text();
            root.noteMissing = false;
        }
        onLoadFailed: error => {
            root.noteText = "";
            root.noteMissing = true;
        }
    }

    // A file that does not exist yet cannot be watched: look again now and then.
    Timer {
        interval: 1500
        repeat: true
        running: root.previewing && root.noteMissing
        onTriggered: noteFile.reload()
    }

    // ---- layout ------------------------------------------------------------

    // A line the tab has to say, with its buttons: a card with the secondary line in `tone`.
    component Notice: Item {
        id: notice

        property string message: ""
        property color tone: Theme.accentDim
        default property alias actions: actionRow.data

        width: parent ? parent.width : 0
        implicitHeight: Math.max(label.implicitHeight, actionRow.implicitHeight) + 24
        height: implicitHeight

        CutShape {
            anchors.fill: parent
            cut: Theme.cutSmall
            fillColor: Theme.alpha(Theme.ink, 0.70)
            frame: "secondary"
            lineColor: notice.tone
        }

        RoleText {
            id: label

            anchors.left: parent.left
            anchors.right: actionRow.left
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 16
            anchors.rightMargin: 12
            role: "note"
            wrapMode: Text.Wrap
            text: notice.message
        }

        Row {
            id: actionRow

            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 26
        anchors.rightMargin: 26
        anchors.topMargin: 25
        anchors.bottomMargin: 28
        spacing: 0

        // The header: the file, and the preview switch.
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            spacing: 12

            RoleText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                elide: Text.ElideMiddle
                color: root.editedDate === root.today ? Theme.fg : Theme.mutedT
                text: root.relPath(root.editedDate)
            }

            RoleText {
                visible: root.editedDate !== root.today
                role: "caption"
                color: Theme.mutedT
                text: "not today"
            }

            Button {
                kind: "ghost"
                label: "preview"
                toggled: root.previewing
                onClicked: root.togglePreview()
            }
        }

        Column {
            id: notices

            Layout.fillWidth: true
            Layout.topMargin: visible ? 12 : 0
            spacing: 10
            visible: root.newDayPending || root.editorStopped

            Notice {
                visible: root.newDayPending
                message: "New day: " + root.today + ". The editor is still on " + root.editedDate + "."

                Button {
                    label: "switch"
                    onClicked: root.switchToToday()
                }

                Button {
                    label: "keep"
                    onClicked: root.keptDate = root.today
                }
            }

            Notice {
                visible: root.editorStopped
                tone: Theme.mix(Theme.urgent, 0.6, Theme.edge)
                message: "Helix exited."

                Button {
                    label: "restart"
                    danger: true
                    onClicked: root.restartEditor()
                }
            }
        }

        // The frame: the terminal or the preview sits inside it, 6 px in so that the
        // terminal's square corners stay inside the cut ones.
        Item {
            id: body

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 12

            CutShape {
                anchors.fill: parent
                cut: Theme.cutSmall
                fillColor: Theme.alpha(Theme.ink, 0.70)
                frame: "secondary"
                lineColor: Theme.edge
            }

            Loader {
                id: editor

                anchors.fill: parent
                anchors.margins: 6
                active: false
                visible: !root.previewing
            }

            RoleText {
                anchors.fill: parent
                anchors.margins: 18
                visible: !root.previewing && !root.configured
                role: "note"
                wrapMode: Text.Wrap
                color: Theme.urgT
                text: "wikiDir is not set in config.json, so there is no note to edit."
            }

            RoleText {
                anchors.fill: parent
                anchors.margins: 18
                visible: !root.previewing && editor.status === Loader.Error
                role: "note"
                wrapMode: Text.Wrap
                color: Theme.urgT
                text: "The terminal widget did not load, so the editor is unavailable.\n\n"
                    + "Install the Arch package qmltermwidget (it provides the QML module QMLTermWidget 2.0) "
                    + "and restart the shell. The reason is in the quickshell log.\n\n"
                    + "The preview still works: press PREVIEW."
            }

            Item {
                anchors.fill: parent
                anchors.margins: 1
                visible: root.previewing
                clip: true

                Flickable {
                    id: scroller

                    function scrollBy(dy: real): void {
                        contentY = Math.max(0, Math.min(contentHeight - height, contentY + dy));
                    }

                    anchors.fill: parent
                    anchors.rightMargin: 12
                    clip: true
                    contentWidth: width
                    contentHeight: markdown.height + 36
                    boundsBehavior: Flickable.StopAtBounds

                    Keys.onPressed: event => {
                        const line = Theme.roles.body.size * 1.6;
                        const page = height - 2 * line;
                        switch (event.key) {
                        case Qt.Key_Up:
                        case Qt.Key_K:
                            scrollBy(-line);
                            break;
                        case Qt.Key_Down:
                        case Qt.Key_J:
                            scrollBy(line);
                            break;
                        case Qt.Key_PageUp:
                            scrollBy(-page);
                            break;
                        case Qt.Key_PageDown:
                        case Qt.Key_Space:
                            scrollBy(page);
                            break;
                        case Qt.Key_Home:
                        case Qt.Key_G:
                            if (event.key === Qt.Key_G && (event.modifiers & Qt.ShiftModifier))
                                scrollBy(contentHeight);
                            else
                                contentY = 0;
                            break;
                        case Qt.Key_End:
                            scrollBy(contentHeight);
                            break;
                        default:
                            return;
                        }
                        event.accepted = true;
                    }

                    RoleText {
                        id: markdown

                        x: 18
                        y: 18
                        width: scroller.width - 36
                        role: "body"
                        wrapMode: Text.Wrap
                        textFormat: Text.MarkdownText
                        linkColor: Theme.accT
                        text: root.previewMarkdown
                        onLinkActivated: link => root.openLink(link)

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.NoButton
                            cursorShape: markdown.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
                        }
                    }
                }

                ScrollMark {
                    flick: scroller
                    x: parent.width - 6
                    y: 0
                    height: parent.height
                }
            }
        }
    }
}
