pragma Singleton
import QtQuick
import QtQml.Models
import Quickshell
import Quickshell.Wayland
import "../theme"

// Native Wayland ext-idle-notify-v1 power & idle manager + minute-precision auto-theme scheduler.
// Zero external daemons, zero polling timers, 0.00% idle CPU.
QtObject {
    id: root

    // Track last scheduled theme target so manual theme toggles aren't overridden until the next schedule boundary
    property string _lastScheduledMode: ""
    // Armed only after a manual "Turn off display" click so any mouse/key input guarantees dpms-on
    property bool _manualDpmsArmed: false

    property Timer manualDpmsDelayTimer: Timer {
        interval: 450
        repeat: false
        running: false
        onTriggered: {
            root._manualDpmsArmed = true;
            Quickshell.execDetached(["umbriel", "msg", "dpms-off"]);
        }
    }

    property IdleMonitor manualWakeMonitor: IdleMonitor {
        enabled: root._manualDpmsArmed
        timeout: 1
        respectInhibitors: false
        onIsIdleChanged: {
            if (!isIdle && root._manualDpmsArmed) {
                root._manualDpmsArmed = false;
                root.turnOnScreenNow();
            }
        }
    }

    function turnOffScreenNow() {
        // Brief 450ms delay so releasing the mouse button does not immediately re-wake DPMS
        manualDpmsDelayTimer.restart();
    }

    function turnOnScreenNow() {
        manualDpmsDelayTimer.stop();
        _manualDpmsArmed = false;
        Quickshell.execDetached(["umbriel", "msg", "dpms-on"]);
    }

    function lockNow() {
        if (!LockService.locked) {
            LockService.lock();
        }
    }

    function suspendNow() {
        if (SettingsService.powerLockBeforeSuspend && !LockService.locked) {
            LockService.lockAndSuspend();
        } else {
            LockService.suspend();
        }
    }

    // The idle monitors are never changed once created: after a property change (the
    // inhibitor rule flipped on every lock and unlock) an IdleMonitor stopped reporting idle,
    // so the screen stayed on at the lock screen and the laptop never suspended. Each
    // Instantiator below builds a fresh monitor whenever its settings or the lock state change.

    // While locked the screen goes dark after a minute without input (also after something
    // wakes it), and suspend counts from the lock: what is left of the suspend delay after
    // the auto-lock delay, at least a minute.
    readonly property int _screenOffSec: LockService.locked ? 60 : Math.max(60, SettingsService.powerScreenOffMin * 60)
    readonly property int _suspendSec: LockService.locked
        ? Math.max(60, (SettingsService.powerSuspendMin - Math.max(0, SettingsService.powerLockMin)) * 60)
        : Math.max(60, SettingsService.powerSuspendMin * 60)
    // App inhibitors (video, calls) count only while unlocked
    readonly property bool _respectInhibitors: !LockService.locked && SettingsService.powerRespectInhibitors

    // 1. Automatic Display DPMS off/on
    property Instantiator screenOffMonitor: Instantiator {
        model: SettingsService.powerScreenOffMin > 0
            ? [{ timeout: root._screenOffSec, respect: root._respectInhibitors }]
            : []
        delegate: IdleMonitor {
            required property var modelData
            timeout: modelData.timeout
            respectInhibitors: modelData.respect
            onIsIdleChanged: {
                if (isIdle) {
                    Quickshell.execDetached(["umbriel", "msg", "dpms-off"]);
                } else {
                    root.turnOnScreenNow();
                }
            }
        }
    }

    // 2. Automatic Screen Lock
    property Instantiator lockMonitor: Instantiator {
        model: SettingsService.powerLockMin > 0
            ? [{ timeout: Math.max(60, SettingsService.powerLockMin * 60), respect: SettingsService.powerRespectInhibitors }]
            : []
        delegate: IdleMonitor {
            required property var modelData
            timeout: modelData.timeout
            respectInhibitors: modelData.respect
            onIsIdleChanged: {
                if (isIdle && !LockService.locked) {
                    LockService.lock();
                }
            }
        }
    }

    // 3. Automatic Suspend
    property Instantiator suspendMonitor: Instantiator {
        model: SettingsService.powerSuspendMin > 0
            ? [{ timeout: root._suspendSec, respect: root._respectInhibitors }]
            : []
        delegate: IdleMonitor {
            required property var modelData
            timeout: modelData.timeout
            respectInhibitors: modelData.respect
            onIsIdleChanged: {
                if (isIdle) {
                    root.suspendNow();
                }
            }
        }
    }

    // 4. Automatic Light / Dark Theme scheduler (0.00% CPU when disabled; resilient to suspend/resume)
    property SystemClock themeClock: SystemClock {
        enabled: SettingsService.autoThemeEnabled
        precision: SystemClock.Minutes
        onDateChanged: root.evaluateAutoTheme(false)
    }

    function _computeScheduledMode(dateObj) {
        const d = dateObj || new Date();
        const h = d.getHours();
        const lightH = SettingsService.autoThemeLightHour;
        const darkH = SettingsService.autoThemeDarkHour;
        if (lightH === darkH) {
            return Theme.mode;
        }
        let shouldBeDark = false;
        if (lightH < darkH) {
            shouldBeDark = (h < lightH || h >= darkH);
        } else {
            shouldBeDark = (h >= darkH && h < lightH);
        }
        return shouldBeDark ? "dark" : "light";
    }

    function evaluateAutoTheme(forceApply) {
        if (!SettingsService.autoThemeEnabled) {
            root._lastScheduledMode = "";
            return;
        }
        const target = _computeScheduledMode(themeClock.date || new Date());
        if (forceApply || root._lastScheduledMode !== target) {
            root._lastScheduledMode = target;
            if (Theme.mode !== target) {
                SettingsService.setThemeMode(target, true);
            }
        }
    }

    property Connections settingsWatcher: Connections {
        target: SettingsService
        function onAutoThemeEnabledChanged() {
            if (SettingsService.autoThemeEnabled) {
                root.evaluateAutoTheme(true);
            } else {
                root._lastScheduledMode = "";
            }
        }
        function onAutoThemeLightHourChanged() {
            root.evaluateAutoTheme(true);
        }
        function onAutoThemeDarkHourChanged() {
            root.evaluateAutoTheme(true);
        }
    }

    Component.onCompleted: {
        if (SettingsService.autoThemeEnabled) {
            evaluateAutoTheme(true);
        }
    }
}
