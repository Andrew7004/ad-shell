pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The primary Files window's state plus the list of extra Files windows.
// Everything the rest of the shell calls (openWindow, toggleWindow, revealItem,
// startPicker, openDeviceByPath) goes to the primary window.
FilesState {
    id: svc
    isPrimary: true

    // Extra windows: one entry per window ({ wid, startPath }); shell.qml instantiates them
    property ListModel extraWindows: ListModel {}
    property int _nextWindowId: 1

    // Open another Files window at path (the primary one if it is closed); empty path = home
    function newWindow(path) {
        const p = String(path || "").trim();
        if (!svc.open) {
            svc.openWindow(p.length > 0 ? p : svc.homePath);
            return;
        }
        svc.extraWindows.append({ wid: svc._nextWindowId, startPath: p.length > 0 ? p : svc.homePath });
        svc._nextWindowId += 1;
    }

    // ========================================================================
    // Per-folder sort order, shared by every Files window and kept across sessions
    // in ~/.config/kj-shell/files-sort.json ({ "<folder>": { "sortBy", "sortDesc" } }).
    // Folders on the default order (newest first) are not stored.
    // ========================================================================
    readonly property string defaultSortBy: "mtime"
    readonly property bool defaultSortDesc: true
    readonly property int _maxFolderSorts: 1000
    property var folderSorts: ({})

    readonly property string _folderSortsPath: (Quickshell.env("XDG_CONFIG_HOME")
        || ((Quickshell.env("HOME") || "") + "/.config")) + "/kj-shell/files-sort.json"

    property FileView folderSortsFile: FileView {
        path: svc._folderSortsPath
        blockLoading: true
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text() || "{}");
                svc.folderSorts = (d && typeof d === "object" && !Array.isArray(d)) ? d : {};
            } catch (err) {
                svc.folderSorts = {};
            }
        }
    }

    function _sortKey(path) {
        let p = String(path || "").trim();
        while (p.length > 1 && p.endsWith("/")) {
            p = p.substring(0, p.length - 1);
        }
        return p;
    }

    function sortFor(path) {
        const e = svc.folderSorts[svc._sortKey(path)];
        const valid = ["name", "size", "mtime", "type"];
        if (e && valid.indexOf(e.sortBy) >= 0) {
            return { sortBy: e.sortBy, sortDesc: Boolean(e.sortDesc) };
        }
        return { sortBy: svc.defaultSortBy, sortDesc: svc.defaultSortDesc };
    }

    function rememberSort(path, sortBy, sortDesc) {
        const key = svc._sortKey(path);
        if (key.length === 0) {
            return;
        }
        const next = Object.assign({}, svc.folderSorts);
        delete next[key];
        if (sortBy !== svc.defaultSortBy || Boolean(sortDesc) !== svc.defaultSortDesc) {
            next[key] = { sortBy: sortBy, sortDesc: Boolean(sortDesc) };
        }
        const keys = Object.keys(next);
        if (keys.length > svc._maxFolderSorts) {
            delete next[keys[0]];  // drop the oldest remembered folder
        }
        svc.folderSorts = next;
        svc.folderSortsFile.setText(JSON.stringify(next, null, 1) + "\n");
    }

    function _removeWindow(wid) {
        for (let i = 0; i < svc.extraWindows.count; ++i) {
            if (svc.extraWindows.get(i).wid === wid) {
                svc.extraWindows.remove(i);
                return;
            }
        }
    }
}
