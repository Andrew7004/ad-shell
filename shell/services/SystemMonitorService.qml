pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Adaptive kernel telemetry service backed by scripts/kj-monitor-tool.
// Zero idle CPU/RAM when both bar metrics and SystemMonitorPopover are closed.
QtObject {
    id: root

    property int cpuPct: 0
    property real cpuGhz: 0.0
    property int threads: 0
    property real ramUsedGib: 0.0
    property real ramTotalGib: 0.0
    property int ramPct: 0
    property int cpuTemp: -1
    property int gpuTemp: -1
    property string netIface: ""
    property int netDownBps: 0
    property int netUpBps: 0
    property bool batteryPresent: false
    property int batteryPercent: 0
    property string batteryStatus: "unknown"
    property real batteryWatts: 0.0
    property int batteryMinutesLeft: -1
    property var topProcs: []

    readonly property bool batteryCharging: batteryStatus === "charging"
    readonly property bool batteryLow: batteryPresent && !batteryCharging && batteryPercent <= 20
    readonly property bool batteryCritical: batteryPresent && !batteryCharging && batteryPercent <= 10
    readonly property string batteryIconName: {
        if (batteryCharging) return "battery-charging";
        if (batteryPercent <= 20) return "battery-low";
        if (batteryPercent <= 65) return "battery-medium";
        return "battery-full";
    }

    // Rolling sparkline history (last 18 samples)
    property var cpuHistory: []
    property var netHistory: []
    property bool hasData: false

    readonly property bool isPopoverOpen: ControlCenterService.activePopover === "monitor"
    readonly property bool shouldRun: !LockService.locked && ((SettingsService.showBarMetrics && SettingsService.anyBarMetric) || isPopoverOpen)

    readonly property string toolPath: {
        const base = (Quickshell.env("KJ_SCRIPTS_DIR") || "").trim()
            || ((Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config")) + "/kj-shell/scripts");
        return base + "/kj-monitor-tool";
    }

    function _syncMode() {
        if (!monitorProc.running) {
            return;
        }
        monitorProc.write(root.isPopoverOpen ? "detail\n" : "compact\n");
    }

    onIsPopoverOpenChanged: _syncMode()

    property int _restartAttempts: 0

    property Timer restartTimer: Timer {
        id: restartTimer
        interval: 2000
        repeat: false
        onTriggered: {
            if (root.shouldRun && !monitorProc.running) {
                monitorProc.running = true;
            }
        }
    }

    property Process monitorProc: Process {
        command: [root.toolPath]
        running: root.shouldRun
        stdinEnabled: true

        onStarted: {
            root._restartAttempts = 0;
            root._syncMode();
        }

        onExited: function(exitCode) {
            if (root.shouldRun && exitCode !== 0 && root._restartAttempts < 3) {
                root._restartAttempts += 1;
                restartTimer.restart();
            }
        }

        stdout: SplitParser {
            onRead: function(line) {
                const trimmed = (line || "").trim();
                if (trimmed.length === 0) {
                    return;
                }
                try {
                    const d = JSON.parse(trimmed);
                    root.cpuPct = Math.max(0, Math.min(100, Number(d.cpuPct) || 0));
                    root.cpuGhz = Number(d.cpuGhz) || 0;
                    root.threads = Number(d.threads) || 0;
                    root.ramUsedGib = Number(d.ramUsedGib) || 0;
                    root.ramTotalGib = Number(d.ramTotalGib) || 0;
                    root.ramPct = Math.max(0, Math.min(100, Number(d.ramPct) || 0));
                    root.cpuTemp = (typeof d.cpuTemp === "number") ? d.cpuTemp : -1;
                    root.gpuTemp = (typeof d.gpuTemp === "number") ? d.gpuTemp : -1;
                    root.netIface = String(d.netIface || "");
                    root.netDownBps = Math.max(0, Number(d.netDownBps) || 0);
                    root.netUpBps = Math.max(0, Number(d.netUpBps) || 0);
                    if (d.battery && typeof d.battery === "object" && d.battery.present) {
                        root.batteryPresent = true;
                        root.batteryPercent = Math.max(0, Math.min(100, Number(d.battery.percent) || 0));
                        root.batteryStatus = String(d.battery.status || "unknown");
                        root.batteryWatts = Math.max(0, Number(d.battery.watts) || 0);
                        root.batteryMinutesLeft = (typeof d.battery.minutesLeft === "number") ? d.battery.minutesLeft : -1;
                    } else {
                        root.batteryPresent = false;
                        root.batteryPercent = 0;
                        root.batteryStatus = "unknown";
                        root.batteryWatts = 0.0;
                        root.batteryMinutesLeft = -1;
                    }
                    if (Array.isArray(d.topProcs) && d.topProcs.length > 0) {
                        root.topProcs = d.topProcs;
                    }

                    const nextCpu = root.cpuHistory.slice();
                    nextCpu.push(root.cpuPct);
                    if (nextCpu.length > 18) {
                        nextCpu.shift();
                    }
                    root.cpuHistory = nextCpu;

                    const nextNet = root.netHistory.slice();
                    nextNet.push(root.netDownBps);
                    if (nextNet.length > 18) {
                        nextNet.shift();
                    }
                    root.netHistory = nextNet;

                    root.hasData = true;
                } catch (err) {
                    // Ignore malformed lines
                }
            }
        }
    }

    function formatSpeed(bps, compact) {
        const b = Math.max(0, Number(bps) || 0);
        if (b >= 1024 * 1024) {
            const mb = b / (1024.0 * 1024.0);
            const str = mb >= 10 ? mb.toFixed(0) : mb.toFixed(1);
            return compact ? (str + "M") : (str + " MB/s");
        }
        const kb = Math.round(b / 1024.0);
        return compact ? (kb + "K") : (kb + " KB/s");
    }

    function formatRamMb(mb) {
        const v = Math.max(0, Number(mb) || 0);
        if (v >= 1024) {
            return (v / 1024.0).toFixed(1) + " GiB";
        }
        return Math.round(v) + " MiB";
    }

    function formatBatteryTime(mins) {
        const m = Math.floor(Number(mins) || 0);
        if (m <= 0) {
            return "";
        }
        const h = Math.floor(m / 60);
        const rem = m % 60;
        if (h > 0) {
            return h + "h " + (rem < 10 ? ("0" + rem) : String(rem)) + "m";
        }
        return rem + "m";
    }
}
