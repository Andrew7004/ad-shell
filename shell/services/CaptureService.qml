pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../i18n"

QtObject {
    id: root

    // Independent state: never closes ControlCenter popovers or AppLauncher
    property bool captureOpen: false
    property bool overlayOpen: false
    property bool busy: false
    property int countdownRemaining: 0

    // User preferences
    property string mode: "area" // "area" | "window" | "screen"
    // Monitor for "screen" mode (output name), or "" for every monitor in one image
    property string screenTarget: ""

    // Screen mode on one monitor: screenName is an output name, "" means all of them
    function captureScreen(screenName) {
        screenTarget = screenName || "";
        mode = "screen";
        startCapture();
    }

    // grim writes the whole layout at the highest output scale
    function _layoutScale() {
        let scale = 1;
        const list = Quickshell.screens || [];
        for (let i = 0; i < list.length; ++i) {
            if (list[i].devicePixelRatio > scale) {
                scale = list[i].devicePixelRatio;
            }
        }
        return scale;
    }

    function _finalizeScreen() {
        const list = Quickshell.screens || [];
        for (let i = 0; i < list.length && root.screenTarget.length > 0; ++i) {
            const s = list[i];
            if (s.name === root.screenTarget) {
                const k = _layoutScale();
                finalizeCapture(true, s.x * k, s.y * k, s.width * k, s.height * k);
                return;
            }
        }
        finalizeCapture(false, 0, 0, 0, 0);
    }
    property int delaySeconds: 0 // 0 | 3 | 5
    property bool copyToClipboard: true
    property bool saveToFile: false

    // Temporary pre-capture / frozen PNG path under $XDG_RUNTIME_DIR (or user-private ~/.cache/kj-shell)
    readonly property string tempDir: {
        const xdg = (Quickshell.env("XDG_RUNTIME_DIR") || "").trim();
        if (xdg.length > 0) {
            return xdg;
        }
        const home = (Quickshell.env("HOME") || "").trim();
        return home.length > 0 ? (home + "/.cache/kj-shell") : "/tmp";
    }
    property string frozenImagePath: ""
    property string pendingTargetPath: ""
    property string pendingAction: "" // "openPopover" | "postDelay"
    property string lastSavedPath: ""

    signal captureFlash(bool hasCrop, real x, real y, real w, real h)

    readonly property string copyScriptPath: {
        const base = (Quickshell.env("KJ_SCRIPTS_DIR") || "").trim()
            || ((Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config")) + "/kj-shell/scripts");
        return base + "/kj-capture-copy";
    }

    function padTwo(n) {
        return n < 10 ? ("0" + n) : String(n);
    }

    function makeTempPath(prefix) {
        return tempDir + "/kj-capture-" + prefix + "-" + Date.now() + "-" + Math.floor(Math.random() * 1000000) + ".png";
    }

    function makeSavePath() {
        const home = Quickshell.env("HOME") || "";
        const xdgPic = (Quickshell.env("XDG_PICTURES_DIR") || "").trim().replace(/\/+$/, "");
        const baseDir = xdgPic.length > 0
            ? (xdgPic + "/" + Strings.tr("Screenshots", "Capturas"))
            : (home + "/" + Strings.tr("Pictures/Screenshots", "Imágenes/Capturas"));
        const now = new Date();
        const stamp = now.getFullYear()
            + padTwo(now.getMonth() + 1)
            + padTwo(now.getDate())
            + "-"
            + padTwo(now.getHours())
            + padTwo(now.getMinutes())
            + padTwo(now.getSeconds());
        return baseDir + "/kj-" + stamp + ".png";
    }

    function cleanupTemp(path) {
        if (path && path.indexOf(tempDir + "/kj-capture-") === 0) {
            Quickshell.execDetached(["rm", "-f", "--", path]);
        }
    }

    function toggleCopy() {
        if (copyToClipboard && !saveToFile) {
            return; // At least one destination must stay active
        }
        copyToClipboard = !copyToClipboard;
    }

    function toggleSave() {
        if (saveToFile && !copyToClipboard) {
            return; // At least one destination must stay active
        }
        saveToFile = !saveToFile;
    }

    function cycleDelay() {
        if (delaySeconds === 0) {
            delaySeconds = 3;
        } else if (delaySeconds === 3) {
            delaySeconds = 5;
        } else {
            delaySeconds = 0;
        }
    }

    function startCaptureWithMode(nextMode) {
        if (nextMode === "area" || nextMode === "window" || nextMode === "screen") {
            mode = nextMode;
        }
        if (nextMode === "screen") {
            screenTarget = "";
        }
        startCapture();
    }

    // Open centered popover via shortcut/IPC (mutually exclusive with other centered popovers)
    function open() {
        if (busy || overlayOpen || countdownRemaining > 0) {
            return;
        }
        if (captureOpen) {
            return;
        }
        ControlCenterService.hide();
        LauncherService.hide();
        SwitcherService.cancel();
        cleanupTemp(frozenImagePath);
        frozenImagePath = "";
        pendingTargetPath = makeTempPath("pre");
        pendingAction = "openPopover";
        busy = true;
        grimProcess.command = ["grim", pendingTargetPath];
        grimProcess.running = true;
    }

    function close() {
        captureOpen = false;
        if (!overlayOpen && countdownRemaining === 0 && !busy && frozenImagePath.length > 0) {
            cleanupTemp(frozenImagePath);
            frozenImagePath = "";
        }
    }

    function toggle() {
        if (captureOpen) {
            close();
        } else {
            open();
        }
    }

    function startCapture() {
        if (busy) {
            return;
        }
        captureOpen = false;

        if (delaySeconds === 0) {
            if (frozenImagePath.length === 0) {
                NotificationService.notify(
                    Strings.captureAppName,
                    Strings.captureErrorTitle,
                    Strings.captureFailedBody,
                    { critical: true }
                );
                return;
            }
            if (mode === "screen") {
                _finalizeScreen();
            } else {
                overlayOpen = true;
            }
            return;
        }

        // Delay > 0: discard initial pre-capture and start countdown OSD
        cleanupTemp(frozenImagePath);
        frozenImagePath = "";
        countdownRemaining = delaySeconds;
        countdownTimer.restart();
    }

    function cancelOverlay() {
        overlayOpen = false;
        cleanupTemp(frozenImagePath);
        frozenImagePath = "";
    }

    function cancelAll() {
        countdownTimer.stop();
        postCountdownTimer.stop();
        countdownRemaining = 0;
        captureOpen = false;
        overlayOpen = false;
        busy = false;
        pendingAction = "";
        if (grimProcess.running) {
            grimProcess.running = false;
        }
        if (pendingTargetPath.length > 0) {
            cleanupTemp(pendingTargetPath);
            pendingTargetPath = "";
        }
        if (frozenImagePath.length > 0) {
            cleanupTemp(frozenImagePath);
            frozenImagePath = "";
        }
    }

    function confirmCrop(x, y, w, h) {
        const rx = Math.max(0, Math.round(x));
        const ry = Math.max(0, Math.round(y));
        const rw = Math.round(w);
        const rh = Math.round(h);
        if (rw < 8 || rh < 8) {
            cancelOverlay();
            return;
        }
        overlayOpen = false;
        finalizeCapture(true, rx, ry, rw, rh);
    }

    function finalizeCapture(hasCrop, x, y, w, h) {
        if (frozenImagePath.length === 0) {
            return;
        }
        const src = frozenImagePath;
        frozenImagePath = "";
        const doCopy = copyToClipboard ? "1" : "0";
        const dest = saveToFile ? makeSavePath() : "";
        lastSavedPath = dest;

        const args = [copyScriptPath, src, doCopy, dest];
        if (hasCrop) {
            args.push(String(x), String(y), String(w), String(h));
        }
        busy = true;
        SoundService.play("shutter");
        captureFlash(hasCrop, x, y, w, h);
        finalizeProcess.command = args;
        finalizeProcess.running = true;
    }

    property Timer countdownTimer: Timer {
        interval: 1000
        repeat: true
        onTriggered: {
            if (root.countdownRemaining > 1) {
                root.countdownRemaining -= 1;
            } else {
                stop();
                root.countdownRemaining = 0;
                postCountdownTimer.restart();
            }
        }
    }

    // One-shot 100ms wait after hiding countdown OSD before firing grim
    property Timer postCountdownTimer: Timer {
        interval: 100
        repeat: false
        onTriggered: {
            if (LockService.locked) {
                root.cancelAll();
                return;
            }
            root.pendingTargetPath = root.makeTempPath("delay");
            root.pendingAction = "postDelay";
            root.busy = true;
            grimProcess.command = ["grim", root.pendingTargetPath];
            grimProcess.running = true;
        }
    }

    property Process grimProcess: Process {
        onExited: function(exitCode) {
            root.busy = false;
            const action = root.pendingAction;
            const target = root.pendingTargetPath;
            root.pendingAction = "";
            root.pendingTargetPath = "";

            if (LockService.locked) {
                root.cleanupTemp(target);
                return;
            }

            if (exitCode !== 0) {
                root.cleanupTemp(target);
                NotificationService.notify(
                    Strings.captureAppName,
                    Strings.captureErrorTitle,
                    Strings.captureMissingGrim,
                    { critical: true }
                );
                return;
            }

            root.frozenImagePath = target;

            if (action === "openPopover") {
                root.captureOpen = true;
            } else if (action === "postDelay") {
                if (root.mode === "screen") {
                    root._finalizeScreen();
                } else {
                    root.overlayOpen = true;
                }
            }
        }
    }

    property Process finalizeProcess: Process {
        onExited: function(exitCode) {
            root.busy = false;
            if (exitCode !== 0) {
                NotificationService.notify(
                    Strings.captureAppName,
                    Strings.captureErrorTitle,
                    Strings.captureFailedBody,
                    { critical: true }
                );
                return;
            }

            let body = Strings.captureCopiedBody;
            if (root.copyToClipboard && root.saveToFile) {
                body = Strings.captureBothBody;
            } else if (root.saveToFile) {
                body = Strings.captureSavedBody;
            }

            NotificationService.notify(
                Strings.captureAppName,
                Strings.captureReadyTitle,
                body,
                { openPath: root.lastSavedPath, silent: true }
            );
        }
    }
}
