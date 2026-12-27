import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../i18n"
import "../../../services"
import "../../ui"
import ".."

Column {
    id: root

    width: parent ? parent.width : 0
    spacing: Theme.bentoSpacing

    // ========================================================================
    // Card 1: Automatic Idle Actions (native Wayland ext-idle-notify-v1)
    // ========================================================================
    BentoCard {
        pad: 10
        spacing: Theme.space2

        UiText {
            role: "micro"
            font.weight: Font.DemiBold
            text: Strings.settingsSectionPowerIdle.toUpperCase()
            color: Theme.textMuted
        }

        // Turn off display (DPMS)
        SettingsRow {
            objectName: "power-screen-off"
            showDivider: false
            title: Strings.settingsPowerScreenOffLabel
            description: Strings.settingsPowerScreenOffDesc

            SegmentedControl {
                model: [
                    { value: 0,  label: Strings.settingsPowerNever },
                    { value: 2,  label: "2m" },
                    { value: 5,  label: "5m" },
                    { value: 10, label: "10m" },
                    { value: 15, label: "15m" },
                    { value: 30, label: "30m" }
                ]
                currentValue: SettingsService.powerScreenOffMin
                textRole: "caption"
                horizontalPad: 6
                onSelected: function(val) { SettingsService.setPowerScreenOffMin(val); }
            }
        }

        // Lock screen
        SettingsRow {
            objectName: "power-lock"
            showDivider: true
            title: Strings.settingsPowerLockLabel
            description: Strings.settingsPowerLockDesc

            SegmentedControl {
                model: [
                    { value: 0,  label: Strings.settingsPowerNever },
                    { value: 2,  label: "2m" },
                    { value: 5,  label: "5m" },
                    { value: 10, label: "10m" },
                    { value: 15, label: "15m" },
                    { value: 30, label: "30m" }
                ]
                currentValue: SettingsService.powerLockMin
                textRole: "caption"
                horizontalPad: 6
                onSelected: function(val) { SettingsService.setPowerLockMin(val); }
            }
        }

        // Suspend system
        SettingsRow {
            objectName: "power-suspend"
            showDivider: true
            title: Strings.settingsPowerSuspendLabel
            description: Strings.settingsPowerSuspendDesc

            SegmentedControl {
                model: [
                    { value: 0,  label: Strings.settingsPowerNever },
                    { value: 10, label: "10m" },
                    { value: 15, label: "15m" },
                    { value: 30, label: "30m" },
                    { value: 60, label: "60m" }
                ]
                currentValue: SettingsService.powerSuspendMin
                textRole: "caption"
                horizontalPad: 6
                onSelected: function(val) { SettingsService.setPowerSuspendMin(val); }
            }
        }
    }

    // ========================================================================
    // Card 2: Power & Idle Behavior
    // ========================================================================
    BentoCard {
        pad: 10
        spacing: Theme.space2

        UiText {
            role: "micro"
            font.weight: Font.DemiBold
            text: Strings.settingsSectionPowerBehavior.toUpperCase()
            color: Theme.textMuted
        }

        SettingsRow {
            objectName: "power-lock-before-suspend"
            showDivider: false
            title: Strings.settingsPowerLockBeforeSuspendLabel
            description: Strings.settingsPowerLockBeforeSuspendDesc

            KjSwitch {
                checked: SettingsService.powerLockBeforeSuspend
                onToggled: function(val) { SettingsService.setPowerLockBeforeSuspend(val); }
            }
        }

        SettingsRow {
            objectName: "power-inhibitors"
            showDivider: true
            title: Strings.settingsPowerInhibitorsLabel
            description: Strings.settingsPowerInhibitorsDesc

            KjSwitch {
                checked: SettingsService.powerRespectInhibitors
                onToggled: function(val) { SettingsService.setPowerRespectInhibitors(val); }
            }
        }
    }

    // ========================================================================
    // Card 3: Quick Immediate Actions
    // ========================================================================
    BentoCard {
        pad: 10
        spacing: Theme.space2

        UiText {
            role: "micro"
            font.weight: Font.DemiBold
            text: Strings.settingsSectionPowerQuick.toUpperCase()
            color: Theme.textMuted
        }

        RowLayout {
            width: parent.width
            spacing: Theme.space2

            ActionButton {
                Layout.fillWidth: true
                size: "small"
                variant: "secondary"
                iconName: "monitor"
                iconSize: 13
                text: Strings.settingsPowerScreenOffNow
                onClicked: PowerService.turnOffScreenNow()
            }

            ActionButton {
                Layout.fillWidth: true
                size: "small"
                variant: "secondary"
                iconName: "lock"
                iconSize: 13
                text: Strings.sessionLock
                onClicked: PowerService.lockNow()
            }

            ActionButton {
                Layout.fillWidth: true
                size: "small"
                variant: "secondary"
                iconName: "moon"
                iconSize: 13
                text: Strings.sessionSuspend
                onClicked: PowerService.suspendNow()
            }
        }
    }
}
