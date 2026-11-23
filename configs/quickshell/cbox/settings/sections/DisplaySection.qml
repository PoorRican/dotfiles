import QtQuick
import qs
import qs.display
import qs.deco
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

    // The page is 527 px wide whatever it holds; see LookSection.
    implicitWidth: 527

    onActiveChanged: {
        if (active) {
            NightLight.refresh();
            IdleTimers.reload();
        }
    }

    // ---- night light ---------------------------------------------------------------

    GroupHeading {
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

    GroupHeading {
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

        Button {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            label: IdleTimers.busy ? "working" : "apply"
            kind: enabled ? "primary" : "quiet"
            enabled: IdleTimers.known && IdleTimers.dirty && !IdleTimers.busy
            onClicked: IdleTimers.apply()
        }
    }

    SettingRow {
        label: "packaged timers"
        onActivated: IdleTimers.usePackaged()
        onClicked: IdleTimers.usePackaged()

        RoleText {
            anchors.right: restore.left
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            role: "value"
            text: IdleTimers.known ? IdleTimers.packagedLockMinutes + " / " + IdleTimers.packagedDisplayMinutes + " min" : "unknown"
            color: Theme.mutedT
        }

        Button {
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
