pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../i18n"

// Reactive GPU screen recorder service (0.00% idle CPU when recording === false)
QtObject {
    id: root

    property bool recording: false
    property bool busy: false
    property int elapsedSeconds: 0

    property string quality: "ultra"       // "ultra" | "high" | "compact"
    property string fps: "max"             // "60" | "120" | "max"
    property string area: "screen"         // "screen" | "region"
    property string audioMode: "system"    // "none" | "system" | "mic" | "both"

    property bool available: true
    property string backendName: ""
    property bool supportsRegion: false
    property bool supportsBothAudio: true
    property int maxMonitorFps: 180
    property string installHint: ""

    property string lastOutputPath: ""
    property string errorMessage: ""

    signal recordingStarted()
    signal recordingStopped()

    readonly property bool audioSystem: audioMode === "system" || audioMode === "both"
    readonly property bool audioMic: audioMode === "mic" || audioMode === "both"

    readonly property string toolPath: {
        const base = (Quickshell.env("KJ_SCRIPTS_DIR") || "").trim()
            || ((Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config")) + "/kj-shell/scripts");
        return base + "/kj-record-tool";
    }

    // Strictly inactive at rest (0.00% CPU when recording === false)
    property Timer elapsedTimer: Timer {
        interval: 1000
        repeat: true
        running: root.recording
        onTriggered: root.elapsedSeconds += 1
    }

    property Process capProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.ok) {
                        root.available = Boolean(d.available);
                        root.backendName = d.backend || "";
                        root.supportsRegion = Boolean(d.supportsRegion);
                        root.supportsBothAudio = Boolean(d.supportsBothAudio);
                        if (d.maxFps > 0) root.maxMonitorFps = Number(d.maxFps);
                        root.installHint = d.installHint || "";
                        if (d.prefs) {
                            if (d.prefs.quality) root.quality = d.prefs.quality;
                            if (d.prefs.fps) root.fps = String(d.prefs.fps);
                            if (d.prefs.area) root.area = d.prefs.area;
                            if (d.prefs.audio) root.audioMode = d.prefs.audio;
                        }
                        if (!root.supportsRegion && root.area === "region") {
                            root.area = "screen";
                        }
                    }
                } catch (err) {
                    // Ignore malformed output
                }
            }
        }
    }

    property Process statusProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.ok && d.recording) {
                        root.recording = true;
                        root.elapsedSeconds = Math.max(0, Number(d.elapsedSeconds) || 0);
                        root.backendName = d.backend || root.backendName;
                        root.lastOutputPath = d.outputPath || "";
                    } else {
                        root.recording = false;
                        root.elapsedSeconds = 0;
                    }
                } catch (err) {
                    // Ignore
                }
            }
        }
    }

    property Process actionProc: Process {
        onExited: root.busy = false
        stdout: StdioCollector {
            onStreamFinished: {
                root.busy = false;
                try {
                    const d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.ok) {
                        root.errorMessage = "";
                        if (d.status === "started") {
                            root.recording = true;
                            root.elapsedSeconds = 0;
                            root.lastOutputPath = d.outputPath || "";
                            root.backendName = d.backend || root.backendName;
                            SoundService.play("rec-start");
                            root.recordingStarted();
                        } else if (d.status === "stopped") {
                            root.recording = false;
                            root.elapsedSeconds = 0;
                            root.lastOutputPath = d.outputPath || "";
                            SoundService.play("rec-stop");
                            root.recordingStopped();
                            const durStr = root.formatElapsed(Number(d.durationSec) || 1);
                            const sizeStr = root.formatSize(Number(d.sizeBytes) || 0);
                            NotificationService.notify(
                                Strings.recorderNotifApp,
                                Strings.recorderSavedTitle,
                                durStr + " · " + sizeStr,
                                { openFilesDir: d.outputDir || "", silent: true }
                            );
                        }
                    } else if (d.error) {
                        root.errorMessage = d.error;
                        NotificationService.notify(
                            Strings.recorderNotifApp,
                            Strings.recorderErrorTitle,
                            d.error,
                            { critical: true }
                        );
                    }
                } catch (err) {
                    // Ignore
                }
            }
        }
    }

    Component.onCompleted: {
        refreshCapabilities();
        checkStatus();
    }

    function refreshCapabilities() {
        if (capProc.running) return;
        capProc.command = [root.toolPath, "capabilities"];
        capProc.running = true;
    }

    function checkStatus() {
        if (statusProc.running) return;
        statusProc.command = [root.toolPath, "status"];
        statusProc.running = true;
    }

    function toggleAudioSystem() {
        const nextSys = !root.audioSystem;
        const mic = root.audioMic;
        if (nextSys && mic) root.audioMode = root.supportsBothAudio ? "both" : "system";
        else if (nextSys) root.audioMode = "system";
        else if (mic) root.audioMode = "mic";
        else root.audioMode = "none";
    }

    function toggleAudioMic() {
        const nextMic = !root.audioMic;
        const sys = root.audioSystem;
        if (sys && nextMic) root.audioMode = root.supportsBothAudio ? "both" : "mic";
        else if (nextMic) root.audioMode = "mic";
        else if (sys) root.audioMode = "system";
        else root.audioMode = "none";
    }

    function start() {
        if (root.busy || root.recording) return;
        CaptureService.close();
        ControlCenterService.hide();
        root.busy = true;
        root.errorMessage = "";
        actionProc.command = [
            root.toolPath, "start",
            "--quality", root.quality,
            "--fps", String(root.fps),
            "--area", root.area,
            "--audio", root.audioMode
        ];
        actionProc.running = true;
    }

    function stop() {
        if (root.busy || !root.recording) return;
        root.busy = true;
        actionProc.command = [root.toolPath, "stop"];
        actionProc.running = true;
    }

    function toggle() {
        if (root.recording) {
            stop();
        } else {
            start();
        }
    }

    function formatElapsed(sec) {
        const total = Math.max(0, Math.floor(Number(sec) || 0));
        const h = Math.floor(total / 3600);
        const m = Math.floor((total % 3600) / 60);
        const s = total % 60;
        const mm = m < 10 ? ("0" + m) : String(m);
        const ss = s < 10 ? ("0" + s) : String(s);
        if (h > 0) {
            const hh = h < 10 ? ("0" + h) : String(h);
            return hh + ":" + mm + ":" + ss;
        }
        return mm + ":" + ss;
    }

    function formatSize(bytes) {
        const n = Number(bytes) || 0;
        if (n < 1024 * 1024) return (n / 1024).toFixed(0) + " KB";
        if (n < 1024 * 1024 * 1024) return (n / (1024 * 1024)).toFixed(1) + " MB";
        return (n / (1024 * 1024 * 1024)).toFixed(2) + " GB";
    }
}
