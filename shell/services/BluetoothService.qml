pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../i18n"

QtObject {
    id: root

    property bool available: false
    property bool powered: false
    property bool scanning: false
    property bool busy: false
    property bool autoScanPending: false
    property var devices: []
    property var connectedMacs: ({})
    property var pairedMacs: ({})
    property var deviceMetaByMac: ({}) // mac -> { name, battery, resolved }
    property var infoQueue: []
    property string currentInfoMac: ""
    property bool _connectedInitialized: false

    readonly property string helperPath: {
        const base = (Quickshell.env("KJ_SCRIPTS_DIR") || "").trim()
            || ((Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config")) + "/kj-shell/scripts");
        return base + "/kj-settings-helper";
    }

    readonly property bool hasConnectedDevice: Object.keys(connectedMacs).length > 0

    readonly property var connectedDevice: {
        for (let i = 0; i < devices.length; ++i) {
            if (devices[i] && devices[i].connected) {
                return devices[i];
            }
        }
        return null;
    }

    readonly property var namedDevices: {
        const out = [];
        for (let i = 0; i < devices.length; ++i) {
            const d = devices[i];
            if (d && !d.connected && !d.anonymous) {
                out.push(d);
            }
        }
        return out;
    }

    readonly property var anonymousDevices: {
        const out = [];
        for (let i = 0; i < devices.length; ++i) {
            const d = devices[i];
            if (d && !d.connected && d.anonymous) {
                out.push(d);
            }
        }
        return out;
    }

    readonly property int anonymousCount: anonymousDevices.length

    function isValidMac(mac) {
        return /^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$/.test(mac || "");
    }

    function isMacLikeName(name, mac) {
        const clean = (name || "").trim();
        if (clean.length === 0) {
            return true;
        }
        if (/^([0-9A-Fa-f]{2}[:\-]){5}[0-9A-Fa-f]{2}$/.test(clean)) {
            return true;
        }
        const normName = clean.replace(/-/g, ":").toUpperCase();
        const normMac = (mac || "").trim().replace(/-/g, ":").toUpperCase();
        return normMac.length > 0 && normName === normMac;
    }

    function parseDeviceLines(raw) {
        const results = [];
        const lines = (raw || "").split("\n");
        for (let i = 0; i < lines.length; ++i) {
            const line = lines[i].trim();
            if (!line.startsWith("Device ")) {
                continue;
            }
            const rest = line.slice(7);
            const spaceIdx = rest.indexOf(" ");
            if (spaceIdx === -1) {
                continue;
            }
            const mac = rest.slice(0, spaceIdx).trim();
            const rawName = rest.slice(spaceIdx + 1).trim();
            if (isValidMac(mac)) {
                results.push({ mac: mac, rawName: rawName });
            }
        }
        return results;
    }

    function buildDeviceEntry(mac, rawName) {
        const meta = root.deviceMetaByMac[mac];
        let resolvedName = rawName || "";
        if (meta && meta.name && !isMacLikeName(meta.name, mac)) {
            resolvedName = meta.name;
        }
        const anonymous = isMacLikeName(resolvedName, mac);
        return {
            mac: mac,
            name: anonymous ? mac : resolvedName,
            anonymous: anonymous,
            connected: Boolean(root.connectedMacs[mac]),
            paired: Boolean(root.pairedMacs[mac]),
            battery: (meta && typeof meta.battery === "number") ? meta.battery : -1
        };
    }

    function sortDevices(list) {
        list.sort(function(a, b) {
            if (a.connected !== b.connected) {
                return a.connected ? -1 : 1;
            }
            if (a.paired !== b.paired) {
                return a.paired ? -1 : 1;
            }
            if (a.anonymous !== b.anonymous) {
                return a.anonymous ? 1 : -1;
            }
            return a.name.localeCompare(b.name, Strings.localeCode);
        });
        return list;
    }

    function enqueueInfoLookup(mac) {
        if (!isValidMac(mac)) {
            return;
        }
        if (currentInfoMac === mac || infoQueue.indexOf(mac) !== -1) {
            return;
        }
        infoQueue = infoQueue.concat([mac]);
        processNextInfo();
    }

    function processNextInfo() {
        if (infoProcess.running || infoQueue.length === 0) {
            return;
        }
        const nextMac = infoQueue[0];
        infoQueue = infoQueue.slice(1);
        currentInfoMac = nextMac;
        infoProcess.command = ["bluetoothctl", "info", nextMac];
        infoProcess.running = true;
    }

    function parseDeviceInfo(mac, raw) {
        const lines = (raw || "").split("\n");
        let alias = "";
        let name = "";
        let battery = -1;

        for (let i = 0; i < lines.length; ++i) {
            const line = lines[i].trim();
            if (line.startsWith("Alias:")) {
                alias = line.slice(6).trim();
            } else if (line.startsWith("Name:")) {
                name = line.slice(5).trim();
            } else if (line.startsWith("Battery Percentage:")) {
                const match = line.match(/\((\d+)\)/);
                if (match && match[1]) {
                    battery = parseInt(match[1], 10);
                }
            }
        }

        // Prioritize Alias (if not MAC-like), then Name (if not MAC-like)
        let bestName = "";
        if (!isMacLikeName(alias, mac)) {
            bestName = alias;
        } else if (!isMacLikeName(name, mac)) {
            bestName = name;
        }

        const nextMap = Object.assign({}, root.deviceMetaByMac);
        nextMap[mac] = {
            name: bestName,
            battery: battery,
            resolved: true
        };
        const keys = Object.keys(nextMap);
        if (keys.length > 100) {
            const activeMacs = {};
            const devs = root.devices || [];
            for (let d = 0; d < devs.length; ++d) {
                if (devs[d] && devs[d].mac) {
                    activeMacs[devs[d].mac] = true;
                }
            }
            for (let k = 0; k < keys.length; ++k) {
                const km = keys[k];
                if (km !== mac && !activeMacs[km] && !root.pairedMacs[km] && !root.connectedMacs[km]) {
                    delete nextMap[km];
                }
            }
        }
        root.deviceMetaByMac = nextMap;
        root.syncDeviceFlags();
    }

    property Process infoProcess: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.currentInfoMac.length > 0) {
                    root.parseDeviceInfo(root.currentInfoMac, this.text || "");
                }
            }
        }
        onExited: {
            root.currentInfoMac = "";
            root.processNextInfo();
        }
    }

    property Process showProcess: Process {
        command: ["bluetoothctl", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = this.text || "";
                const hasController = out.indexOf("Controller ") !== -1;
                root.available = hasController;
                root.powered = hasController && out.indexOf("Powered: yes") !== -1;
                if (root.available && root.powered) {
                    root.refreshDevices();
                    if (root.autoScanPending) {
                        root.autoScanPending = false;
                        root.startScan();
                    }
                } else {
                    root.autoScanPending = false;
                    root.devices = [];
                }
            }
        }
        onExited: function(exitCode) {
            if (exitCode !== 0) {
                root.available = false;
                root.powered = false;
                root.autoScanPending = false;
                root.devices = [];
            }
        }
    }

    property Process connectedProcess: Process {
        command: ["bluetoothctl", "devices", "Connected"]
        stdout: StdioCollector {
            onStreamFinished: {
                const prevMap = root.connectedMacs || {};
                const map = {};
                const list = root.parseDeviceLines(this.text);
                let newlyConnectedMac = "";
                for (let i = 0; i < list.length; ++i) {
                    const m = list[i].mac;
                    map[m] = true;
                    root.enqueueInfoLookup(m);
                    if (root._connectedInitialized && !prevMap[m] && newlyConnectedMac.length === 0) {
                        newlyConnectedMac = m;
                    }
                }
                root._connectedInitialized = true;
                root.connectedMacs = map;
                root.syncDeviceFlags();
                if (newlyConnectedMac.length > 0 && !root.busy) {
                    root.routeAudioForMac(newlyConnectedMac);
                }
            }
        }
    }

    property Process pairedProcess: Process {
        command: ["bluetoothctl", "devices", "Paired"]
        stdout: StdioCollector {
            onStreamFinished: {
                const map = {};
                const list = root.parseDeviceLines(this.text);
                for (let i = 0; i < list.length; ++i) {
                    map[list[i].mac] = true;
                    if (!root.deviceMetaByMac[list[i].mac]) {
                        root.enqueueInfoLookup(list[i].mac);
                    }
                }
                root.pairedMacs = map;
                root.syncDeviceFlags();
            }
        }
    }

    property Process allDevicesProcess: Process {
        command: ["bluetoothctl", "devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parsed = root.parseDeviceLines(this.text);
                const list = [];
                for (let i = 0; i < parsed.length; ++i) {
                    const item = parsed[i];
                    const entry = root.buildDeviceEntry(item.mac, item.rawName);
                    list.push(entry);
                    if (
                        (entry.connected || entry.paired) &&
                        !(root.deviceMetaByMac[item.mac] && root.deviceMetaByMac[item.mac].resolved) &&
                        root.infoQueue.length < 20
                    ) {
                        root.enqueueInfoLookup(item.mac);
                    }
                }
                root.devices = root.sortDevices(list);
            }
        }
    }

    // Event-driven debounce while bounded scan is active (0% idle CPU)
    property Timer scanRefreshDebounce: Timer {
        interval: 450
        repeat: false
        onTriggered: root.refreshDevices()
    }

    // Hard 12-second upper bound for automatic/manual discovery
    property Timer scanStopTimer: Timer {
        interval: 12000
        repeat: false
        onTriggered: root.stopScan()
    }

    property Process scanProcess: Process {
        command: ["bluetoothctl", "--timeout", "12", "scan", "on"]
        stdout: SplitParser {
            onRead: function(line) {
                const txt = (line || "").trim();
                if (txt.indexOf("Device ") !== -1) {
                    root.scanRefreshDebounce.restart();
                }
            }
        }
        onExited: {
            root.scanStopTimer.stop();
            root.scanning = false;
            root.refreshDevices();
        }
    }

    property Process stopScanProcess: Process {
        command: ["bluetoothctl", "scan", "off"]
    }

    property Process actionProcess: Process {
        onExited: {
            root.busy = false;
            root.refresh();
        }
    }

    property Timer monitorRefreshDebounce: Timer {
        interval: 250
        repeat: false
        onTriggered: root.refresh()
    }

    property Process btMonitorProcess: Process {
        running: true
        command: [
            "dbus-monitor", "--system",
            "type='signal',sender='org.bluez',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged'"
        ]
        stdout: SplitParser {
            onRead: function(line) {
                const txt = (line || "");
                if (
                    txt.indexOf("\"Connected\"") !== -1 ||
                    txt.indexOf("\"Powered\"") !== -1 ||
                    txt.indexOf("\"Paired\"") !== -1
                ) {
                    root.monitorRefreshDebounce.restart();
                }
            }
        }
    }

    property Process audioRouteProcess: Process {}

    function routeAudioForMac(mac) {
        if (!isValidMac(mac) || audioRouteProcess.running) {
            return;
        }
        audioRouteProcess.command = [root.helperPath, "bt-route-audio", mac];
        audioRouteProcess.running = true;
    }

    function syncDeviceFlags() {
        const updated = [];
        for (let i = 0; i < root.devices.length; ++i) {
            const item = root.devices[i];
            updated.push(root.buildDeviceEntry(item.mac, item.name));
        }
        root.devices = root.sortDevices(updated);
    }

    function refreshDevices() {
        if (!connectedProcess.running) {
            connectedProcess.running = true;
        }
        if (!pairedProcess.running) {
            pairedProcess.running = true;
        }
        if (!allDevicesProcess.running) {
            allDevicesProcess.running = true;
        }
    }

    function refresh() {
        if (!showProcess.running) {
            showProcess.running = true;
        }
    }

    function onPopoverOpened() {
        if (available && powered) {
            refreshDevices();
            startScan();
        } else {
            autoScanPending = true;
            refresh();
        }
    }

    function runAction(cmd) {
        if (!available || busy) {
            return;
        }
        busy = true;
        actionProcess.command = cmd;
        actionProcess.running = true;
    }

    function togglePower() {
        if (powered) {
            stopScan();
        }
        runAction(["bluetoothctl", "power", powered ? "off" : "on"]);
    }

    function startScan() {
        if (!available || !powered || scanning) {
            return;
        }
        scanning = true;
        scanStopTimer.restart();
        scanProcess.running = true;
    }

    function stopScan() {
        autoScanPending = false;
        scanStopTimer.stop();
        scanRefreshDebounce.stop();
        const wasScanning = scanning || scanProcess.running;
        scanning = false;
        if (scanProcess.running) {
            scanProcess.running = false;
        }
        if (wasScanning && available && !stopScanProcess.running) {
            stopScanProcess.running = true;
        }
    }

    function connectDevice(mac) {
        if (!isValidMac(mac)) {
            return;
        }
        runAction([root.helperPath, "bt-connect", mac]);
    }

    function disconnectDevice(mac) {
        if (!isValidMac(mac)) {
            return;
        }
        runAction(["bluetoothctl", "disconnect", mac]);
    }

    function forgetDevice(mac) {
        if (!isValidMac(mac)) {
            return;
        }
        const nextMap = Object.assign({}, root.deviceMetaByMac);
        delete nextMap[mac];
        root.deviceMetaByMac = nextMap;
        runAction(["bluetoothctl", "remove", mac]);
    }

    Component.onCompleted: {
        refresh();
    }
}
