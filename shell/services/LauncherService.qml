pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../i18n"

QtObject {
    id: root

    property bool open: false
    property var _scannedApps: []
    property string _appsToken: ""

    readonly property string helperPath: {
        const base = (Quickshell.env("KJ_SCRIPTS_DIR") || "").trim()
            || ((Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config")) + "/kj-shell/scripts");
        return base + "/kj-settings-helper";
    }

    readonly property var applications: _scannedApps.length > 0
        ? _scannedApps
        : (DesktopEntries.applications ? DesktopEntries.applications.values : [])

    property Process scanProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text || "{}");
                    if (!d.ok) {
                        return;
                    }
                    if (typeof d.token === "string") {
                        root._appsToken = d.token;
                    }
                    if (!d.unchanged && Array.isArray(d.apps)) {
                        root._scannedApps = d.apps;
                    }
                } catch (err) {
                    // Keep existing applications list on parse error
                }
            }
        }
    }

    property Connections desktopEntriesWatcher: Connections {
        target: DesktopEntries.applications
        ignoreUnknownSignals: true
        function onValuesChanged() {
            root.refreshApps(true);
        }
    }

    Component.onCompleted: refreshApps(false)

    function refreshApps(force) {
        if (scanProc.running) {
            return;
        }
        const tok = force ? "" : root._appsToken;
        scanProc.command = [root.helperPath, "scan-apps", tok];
        scanProc.running = true;
    }

    function show() {
        SwitcherService.cancel();
        refreshApps(false);
        open = true;
    }

    function hide() {
        open = false;
    }

    function toggle() {
        if (!open) {
            SwitcherService.cancel();
            refreshApps(false);
        }
        open = !open;
    }

    function filterEntries(rawQuery, entries) {
        const query = (rawQuery || "").trim().toLowerCase();
        const source = entries !== undefined ? entries : root.applications;
        const matches = [];

        for (let i = 0; i < source.length; ++i) {
            const entry = source[i];
            if (!entry || entry.noDisplay || !entry.name) {
                continue;
            }

            if (query.length === 0) {
                matches.push(entry);
                continue;
            }

            const name = entry.name.toLowerCase();
            const genericName = entry.genericName ? entry.genericName.toLowerCase() : "";
            const comment = entry.comment ? entry.comment.toLowerCase() : "";
            const keywords = entry.keywords ? entry.keywords.join(" ").toLowerCase() : "";

            if (
                name.indexOf(query) !== -1 ||
                genericName.indexOf(query) !== -1 ||
                comment.indexOf(query) !== -1 ||
                keywords.indexOf(query) !== -1
            ) {
                matches.push(entry);
            }
        }

        matches.sort(function(a, b) {
            if (query.length > 0) {
                const aStarts = a.name.toLowerCase().indexOf(query) === 0;
                const bStarts = b.name.toLowerCase().indexOf(query) === 0;
                if (aStarts !== bStarts) {
                    return aStarts ? -1 : 1;
                }
            }
            return a.name.localeCompare(b.name, Strings.localeCode);
        });

        return matches;
    }

    // Launches the app whose .desktop id is entryId (pinned bar apps)
    function launchById(entryId) {
        const id = String(entryId || "");
        if (id.length === 0) {
            return;
        }
        const apps = root.applications || [];
        for (let i = 0; i < apps.length; ++i) {
            if (apps[i] && apps[i].id === id) {
                launch(apps[i]);
                return;
            }
        }
        launch({ id: id });
    }

    function launch(entry) {
        if (!entry) {
            return;
        }
        hide();
        if (typeof entry.execute === "function") {
            entry.execute();
            return;
        }
        const nativeList = DesktopEntries.applications ? DesktopEntries.applications.values : [];
        if (entry.id && nativeList) {
            for (let i = 0; i < nativeList.length; ++i) {
                const ne = nativeList[i];
                if (ne && ne.id === entry.id && typeof ne.execute === "function") {
                    ne.execute();
                    return;
                }
            }
        }
        if (entry.desktopPath && entry.desktopPath.length > 0) {
            Quickshell.execDetached(["gio", "launch", "--", entry.desktopPath]);
        } else if (entry.id && entry.id.length > 0) {
            Quickshell.execDetached(["gtk-launch", "--", entry.id]);
        }
    }
}
