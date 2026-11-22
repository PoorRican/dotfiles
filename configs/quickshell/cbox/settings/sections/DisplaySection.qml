import QtQuick
import qs
import qs.display
import qs.panel
import qs.settings

// The screen: the night light (hyprsunset) and the idle timers (lock, display off).
//
// The night light follows Settings.nightLight and Settings.nightLightTemp; the
// shell starts and stops hyprsunset itself (display/NightLight.qml). When
// hyprsunset is not installed the section says which package is missing.
//
// The timers are applied with the Apply row, not on every step: it validates,
// writes the override copy of hypridle.conf and restarts hypr-idle.service
// (display/IdleTimers.qml).
SettingsSection {
    id: root

    title: "display"

    onActiveChanged: {
        if (active) {
            NightLight.refresh();
            IdleTimers.reload();
        }
    }

    // A muted line between rows that turns red when it reports a problem.
    component Report: Item {
        id: report

        property alias text: line.text
        property bool problem: false

        visible: text !== ""
        implicitWidth: 380
        implicitHeight: visible ? line.implicitHeight + Theme.pad : 0
        width: parent ? parent.width : implicitWidth

        PixelText {
            id: line

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.pad
            anchors.rightMargin: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            wrapMode: Text.WordWrap
            color: report.problem ? Theme.urgent : Theme.muted
        }
    }

    component Heading: Item {
        id: heading

        property alias text: caption.text

        implicitWidth: 380
        implicitHeight: Theme.fontSize + Theme.pad
        width: parent ? parent.width : implicitWidth

        PixelText {
            id: caption

            anchors.left: parent.left
            anchors.leftMargin: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.accent
        }
    }

    // ---- night light ---------------------------------------------------------------

    Heading {
        text: "night light"
    }

    ToggleRow {
        label: "enabled"
        value: Settings.nightLight
        onToggled: value => {
            // Cannot be switched on without hyprsunset; switching off always works.
            if (!value || NightLight.usable)
                Settings.set("nightLight", value);
        }
    }

    StepperRow {
        label: "temperature"
        value: Settings.nightLightTemp
        min: 1000
        max: 10000
        step: 250
        unit: "K"
        onMoved: value => Settings.set("nightLightTemp", value)
    }

    Report {
        text: NightLight.status === "off" ? "" : NightLight.status
        problem: NightLight.problem
    }

    SettingNote {
        text: "hyprsunset is started by the shell with the temperature on its command line and ends with the shell; colours are back to normal when it is off. Lower is warmer; 6500 K is neutral."
    }

    // ---- idle timers -----------------------------------------------------------------

    Heading {
        text: "idle"
    }

    StepperRow {
        label: "lock after"
        value: IdleTimers.lockEdit
        min: 1
        max: IdleTimers.maxMinutes
        step: 1
        unit: "min"
        onMoved: value => IdleTimers.setLock(value)
    }

    StepperRow {
        label: "display off after"
        value: IdleTimers.displayEdit
        min: 1
        max: IdleTimers.maxMinutes
        step: 1
        unit: "min"
        onMoved: value => IdleTimers.setDisplay(value)
    }

    SettingRow {
        label: "apply timers"
        onActivated: IdleTimers.apply()
        onClicked: IdleTimers.apply()

        PixelButton {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            label: IdleTimers.busy ? "working" : "apply"
            enabled: IdleTimers.known && IdleTimers.dirty && !IdleTimers.busy
            onClicked: IdleTimers.apply()
        }
    }

    SettingRow {
        label: "packaged timers"
        onActivated: IdleTimers.usePackaged()
        onClicked: IdleTimers.usePackaged()

        PixelText {
            anchors.right: restore.left
            anchors.rightMargin: Theme.pad
            anchors.verticalCenter: parent.verticalCenter
            text: IdleTimers.known ? IdleTimers.packagedLockMinutes + " / " + IdleTimers.packagedDisplayMinutes + " min" : "unknown"
            color: Theme.muted
        }

        PixelButton {
            id: restore

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            label: "restore"
            enabled: IdleTimers.overridden && !IdleTimers.busy
            onClicked: IdleTimers.usePackaged()
        }
    }

    // What is in the way, most important first.
    Report {
        problem: true
        text: !IdleTimers.known
            ? "Cannot read the lock and display-off timers from " + IdleTimers.packagedPath + "."
            : (IdleTimers.overrideBroken
                ? IdleTimers.overridePath + " is not a copy of hypridle.conf with two timers; hypridle may run on it as it is. Restore the packaged timers."
                : (!IdleTimers.verdict.ok ? IdleTimers.verdict.message : ""))
    }

    // The outcome of the last apply or restore, unless it only repeats the line above.
    Report {
        problem: IdleTimers.failed
        text: IdleTimers.notice !== IdleTimers.verdict.message ? IdleTimers.notice : ""
    }

    Report {
        text: IdleTimers.stale
            ? "The override was made from an older hypridle.conf than the packaged one; apply again to bring it up to date."
            : ""
    }

    SettingNote {
        text: "Timer changes need the deployed bin/hypr-idle to take effect: only that script reads " + IdleTimers.overridePath
            + ", and hypr-idle.service reads it when it starts. Until Home Manager has installed it, the service keeps running on the packaged config. Applying writes a copy of hypridle.conf with only the two timeouts changed, then restarts hypr-idle.service. Neither timer ever suspends the machine."
    }
}
