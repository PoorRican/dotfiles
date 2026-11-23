import QtQuick
import qs
import qs.notifications
import qs.deco
import qs.settings

// Notifications: do-not-disturb, how long popups stay, and which applications
// are muted. Every row writes to Settings (notifyDnd, notifyTimeout,
// notifyTimeoutLow; the muted list, notifyMuted, through NotificationCenter).
SettingsSection {
    id: section

    title: "notifications"

    // The page is 527 px wide whatever it holds; see LookSection.
    implicitWidth: 527

    // One application in the muted list or in the list of those seen so far: its
    // name (cut short when it is long) and the button that mutes or unmutes it.
    component AppRow: SettingRow {
        id: appRow

        property string app: ""
        property bool isMuted: false

        onActivated: NotificationCenter.setMuted(app, !isMuted)

        RoleText {
            parent: appRow
            x: 16
            width: Math.max(0, appRow.width - 12 - toggle.width - 16 - x)
            anchors.verticalCenter: parent.verticalCenter
            role: "value"
            elide: Text.ElideRight
            text: appRow.app
            color: appRow.marked ? Theme.fg : Theme.fg2
        }

        Button {
            id: toggle

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            label: appRow.isMuted ? "unmute" : "mute"
            danger: !appRow.isMuted
            onClicked: NotificationCenter.setMuted(appRow.app, !appRow.isMuted)
        }
    }

    readonly property var mutedApps: NotificationCenter.muted.slice().sort((a, b) => a.localeCompare(b))
    readonly property var seenApps: NotificationCenter.seenApps.filter(name => !NotificationCenter.isMuted(name)).sort((a, b) => a.localeCompare(b))

    ToggleRow {
        label: "do not disturb"
        value: Settings.notifyDnd
        onToggled: value => Settings.set("notifyDnd", value)
    }

    SettingNote {
        text: "Silences popups; everything is still kept in the drawer, and critical notifications still pop up. Right click on the bell toggles it."
    }

    StepperRow {
        label: "timeout"
        value: Settings.notifyTimeout
        min: 1
        max: 60
        unit: "s"
        onMoved: value => Settings.set("notifyTimeout", value)
    }

    StepperRow {
        label: "low urgency timeout"
        value: Settings.notifyTimeoutLow
        min: 1
        max: 60
        unit: "s"
        onMoved: value => Settings.set("notifyTimeoutLow", value)
    }

    SettingNote {
        text: "How long a popup stays when the sender sets no timeout. A critical one stays until it is closed."
    }

    GroupHeading {
        text: "muted"
    }

    SettingNote {
        visible: section.mutedApps.length > 0
        text: "Popups are dropped; the notifications are still kept in the drawer."
    }

    EmptyLine {
        visible: section.mutedApps.length === 0
        text: "No application is muted"
    }

    Repeater {
        model: section.mutedApps

        delegate: AppRow {
            required property string modelData

            app: modelData
            isMuted: true
        }
    }

    GroupHeading {
        visible: section.seenApps.length > 0
        text: "seen so far"
    }

    SettingNote {
        visible: section.seenApps.length > 0
        text: "Enter or a click mutes one."
    }

    Repeater {
        model: section.seenApps

        delegate: AppRow {
            required property string modelData

            app: modelData
            isMuted: false
        }
    }
}
