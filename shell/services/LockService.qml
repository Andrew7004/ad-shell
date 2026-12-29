pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import "../theme"
import "../i18n"

QtObject {
    id: root

    property bool locked: false
    property bool unlocking: false
    property bool authenticating: false
    property string statusMessage: ""
    property string pendingPassword: ""
    property string pamConfig: "login"

    // Prefer dedicated /etc/pam.d/kj-lock (safe on Ubuntu & Arch) when installed, fallback to "login"
    property FileView pamProfileProbe: FileView {
        path: "/etc/pam.d/kj-lock"
        preload: true
        printErrors: false
        onLoaded: {
            if ((text() || "").trim().length > 0) {
                root.pamConfig = "kj-lock";
            }
        }
    }

    signal authFailed()

    // Single-shot timer to let WlSessionLock commit its opaque frame before freezing via systemctl suspend
    property Timer suspendDelayTimer: Timer {
        interval: 350
        repeat: false
        running: false
        onTriggered: {
            if (root.locked) {
                root.suspend();
            }
        }
    }

    // Single-shot timer to let the unlock exit animation finish before releasing WlSessionLock
    property Timer unlockFinishTimer: Timer {
        interval: 165
        repeat: false
        onTriggered: {
            root.locked = false;
            root.unlocking = false;
        }
    }

    property PamContext pam: PamContext {
        config: root.pamConfig

        onPamMessage: {
            if (responseRequired) {
                const secret = root.pendingPassword;
                root.pendingPassword = "";
                respond(secret);
            }
        }

        onCompleted: function(result) {
            root.pendingPassword = "";
            root.authenticating = false;

            if (result === PamResult.Success) {
                root.statusMessage = "";
                if (Theme.motionEnabled) {
                    root.unlocking = true;
                    root.unlockFinishTimer.interval = Theme.motionLevel === "reduced" ? 95 : 165;
                    root.unlockFinishTimer.restart();
                } else {
                    root.unlocking = false;
                    root.locked = false;
                }
            } else {
                root.statusMessage = Strings.lockAuthFailed;
                root.authFailed();
            }
        }

        onError: {
            root.pendingPassword = "";
            root.authenticating = false;
            root.statusMessage = Strings.lockAuthFailed;
            root.authFailed();
        }
    }

    // Lock before ANY system sleep (lid, power key, systemctl suspend), not only the shell's own:
    // kj-sleep-lock holds a logind delay inhibitor, says "sleep" on PrepareForSleep and waits
    // for "ready" so the lock screen is drawn before the machine freezes.
    readonly property string _sleepLockTool: {
        const base = (Quickshell.env("KJ_SCRIPTS_DIR") || "").trim()
            || ((Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config")) + "/kj-shell/scripts");
        return base + "/kj-sleep-lock";
    }
    property int _sleepLockRestarts: 0

    // Gives WlSessionLock time to commit its opaque frame before answering "ready"
    property Timer sleepReadyTimer: Timer {
        interval: 350
        repeat: false
        onTriggered: root._answerSleepReady()
    }

    property Timer sleepLockRestartTimer: Timer {
        interval: 5000
        repeat: false
        onTriggered: {
            if (!sleepLockProc.running) {
                sleepLockProc.running = true;
            }
        }
    }

    property Process sleepLockProc: Process {
        command: ["python3", "-I", root._sleepLockTool]
        running: true
        stdinEnabled: true

        onStarted: root._sleepLockRestarts = 0

        onExited: function(exitCode) {
            if (root._sleepLockRestarts < 3) {
                root._sleepLockRestarts += 1;
                root.sleepLockRestartTimer.restart();
            }
        }

        stdout: SplitParser {
            onRead: function(line) {
                if ((line || "").trim() === "sleep") {
                    root._prepareForSleep();
                }
            }
        }
    }

    function _prepareForSleep() {
        if (locked || !SettingsService.powerLockBeforeSuspend) {
            _answerSleepReady();
            return;
        }
        lock();
        sleepReadyTimer.restart();
    }

    function _answerSleepReady() {
        if (sleepLockProc.running) {
            sleepLockProc.write("ready\n");
        }
    }

    function lock() {
        unlockFinishTimer.stop();
        if (pam.active) {
            pam.abort();
        }
        SettingsService.recordingKeybind = false;
        LauncherService.hide();
        ControlCenterService.hide();
        CaptureService.cancelAll();
        SwitcherService.cancel();
        NotificationService.flushToastsOnLock();
        pendingPassword = "";
        authenticating = false;
        unlocking = false;
        statusMessage = "";
        locked = true;
    }

    function suspend() {
        Quickshell.execDetached(["systemctl", "suspend"]);
    }

    function lockAndSuspend() {
        if (locked) {
            suspend();
            return;
        }
        lock();
        suspendDelayTimer.restart();
    }

    function submitPassword(rawPassword) {
        if (!locked || authenticating) {
            return;
        }
        statusMessage = "";
        authenticating = true;
        pendingPassword = rawPassword || "";
        if (!pam.start()) {
            pendingPassword = "";
            authenticating = false;
            statusMessage = Strings.lockAuthFailed;
        }
    }

    function cancelAuth() {
        pendingPassword = "";
        authenticating = false;
        statusMessage = "";
        if (pam.active) {
            pam.abort();
        }
    }
}
