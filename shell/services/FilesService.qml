pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Lazy file manager service (0% idle CPU, zero processes/timers until FilesWindow is opened)
QtObject {
    id: root

    property bool open: false
    property string currentPath: ""
    property string parentPath: "/"
    property string homePath: Quickshell.env("HOME") || "/home"
    property string trashPath: ""
    property bool isTrash: false
    property bool truncated: false
    property bool loading: false

    property var places: []
    property var devices: []
    property var items: []
    property var selectedPaths: []
    property int focusIndex: -1
    property int anchorIndex: -1
    property var backStack: []
    property var forwardStack: []

    property string filterQuery: ""
    property bool showHidden: false
    property string sortBy: "name" // "name" | "size" | "mtime"
    property bool sortDesc: false
    // Zoom levels: 0 = List, 1 = Grid S, 2 = Grid M, 3 = Grid L, 4 = Grid XL
    property int zoomLevel: 0
    readonly property string viewMode: zoomLevel === 0 ? "list" : "grid"

    // Internal clipboard
    property var clipboardPaths: []
    property string clipboardMode: "" // "" | "copy" | "cut"

    // Streaming background task (extract / compress)
    property bool taskBusy: false
    property int taskProgress: 0
    property string taskLabel: ""
    property string taskCurrentItem: ""

    // Inline confirmation prompts
    property string pendingExecPath: ""
    property string pendingExecName: ""
    property string pendingPasswordArchive: ""
    property string pendingPasswordDest: ""

    // Ephemeral feedback pill (anti-flash 250ms + 2.6s hold, zero idle activity)
    property string feedbackText: ""
    property string feedbackKind: "success" // "success" | "error" | "info"
    property bool feedbackVisible: false

    readonly property string toolPath: {
        const base = (Quickshell.env("KJ_SCRIPTS_DIR") || "").trim()
            || ((Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config")) + "/kj-shell/scripts");
        return base + "/kj-files-tool";
    }

    readonly property var filteredItems: {
        const list = root.items || [];
        const q = (root.filterQuery || "").trim().toLowerCase();
        if (q.length === 0) {
            return list;
        }
        const out = [];
        for (let i = 0; i < list.length; ++i) {
            const it = list[i];
            if (it && it.name && it.name.toLowerCase().indexOf(q) !== -1) {
                out.push(it);
            }
        }
        return out;
    }

    property Timer feedbackHideTimer: Timer {
        interval: 2600
        repeat: false
        running: false
        onTriggered: root.feedbackVisible = false
    }

    function showFeedback(text, kind) {
        root.feedbackText = text || "";
        root.feedbackKind = kind || "success";
        root.feedbackVisible = root.feedbackText.length > 0;
        if (root.feedbackVisible) {
            feedbackHideTimer.restart();
        }
    }

    function openWindow(targetPath) {
        const dest = (targetPath && String(targetPath).trim().length > 0)
            ? String(targetPath).trim()
            : (root.currentPath.length > 0 ? root.currentPath : root.homePath);
        root.open = true;
        loadPlaces();
        navigate(dest, false);
    }

    function closeWindow() {
        if (root.taskBusy) {
            cancelTask();
        }
        if (listProc.running) {
            listProc.running = false;
        }
        root.open = false;
        root.pendingExecPath = "";
        root.pendingExecName = "";
        root.pendingPasswordArchive = "";
        root.pendingPasswordDest = "";
        root.filterQuery = "";
        root.selectedPaths = [];
    }

    function toggleWindow(targetPath) {
        if (root.open) {
            closeWindow();
        } else {
            openWindow(targetPath);
        }
    }

    // ========================================================================
    // Subprocesses (explicit argument arrays, zero shell)
    // ========================================================================
    property Process placesProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.ok) {
                        if (d.home) root.homePath = d.home;
                        if (d.trashPath) root.trashPath = d.trashPath;
                        root.places = Array.isArray(d.places) ? d.places : [];
                        root.devices = Array.isArray(d.devices) ? d.devices : [];
                    }
                } catch (err) {
                    // Ignore parse errors
                }
            }
        }
    }

    property Process listProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    const d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.ok) {
                        root.currentPath = d.path || root.currentPath;
                        root.parentPath = d.parent || "/";
                        root.isTrash = Boolean(d.isTrash);
                        root.truncated = Boolean(d.truncated);
                        root.items = Array.isArray(d.items) ? d.items : [];
                        root.selectedPaths = [];
                        root.focusIndex = -1;
                        root.anchorIndex = -1;
                    } else if (d.error) {
                        root.showFeedback(d.error, "error");
                    }
                } catch (err) {
                    root.showFeedback("No se pudo leer la carpeta.", "error");
                }
            }
        }
    }

    property string _pendingOpLabel: ""
    property Process opProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse((this.text || "").trim() || "{}");
                    if (d.ok) {
                        if (d.requires_confirm && d.reason === "executable") {
                            root.pendingExecPath = d.path || "";
                            root.pendingExecName = d.name || "";
                            return;
                        }
                        if (d.isDir && d.path) {
                            root.navigate(d.path, true);
                            return;
                        }
                        if (root._pendingOpLabel.length > 0) {
                            root.showFeedback(root._pendingOpLabel, "success");
                            root._pendingOpLabel = "";
                        }
                        if (!d.opened) {
                            root.refresh();
                        }
                    } else if (d.error) {
                        root.showFeedback(d.error, "error");
                    }
                } catch (err) {
                    // Ignore
                }
            }
        }
    }

    property string _pendingTaskPassword: ""
    property string _pendingTaskArchive: ""
    property string _pendingTaskDest: ""
    property Process taskProc: Process {
        stdinEnabled: true

        onStarted: {
            if (root._pendingTaskPassword.length > 0) {
                taskProc.write(root._pendingTaskPassword + "\n");
                root._pendingTaskPassword = "";
            }
        }

        stdout: SplitParser {
            onRead: function(line) {
                const trimmed = (line || "").trim();
                if (trimmed.length === 0) {
                    return;
                }
                try {
                    const ev = JSON.parse(trimmed);
                    if (ev.type === "progress") {
                        root.taskProgress = Math.max(0, Math.min(100, Number(ev.percent) || 0));
                        root.taskCurrentItem = ev.current || "";
                    } else if (ev.type === "done") {
                        root.taskBusy = false;
                        root.taskProgress = 100;
                        root.showFeedback(root.taskLabel + " · Listo", "success");
                        root.refresh();
                    } else if (ev.type === "error") {
                        root.taskBusy = false;
                        if (ev.needs_password) {
                            root.pendingPasswordArchive = root._pendingTaskArchive;
                            root.pendingPasswordDest = root._pendingTaskDest;
                        } else if (!ev.cancelled) {
                            root.showFeedback(ev.message || "Error en la operación.", "error");
                        } else {
                            root.showFeedback("Operación cancelada", "info");
                        }
                    }
                } catch (err) {
                    // Ignore non-JSON lines
                }
            }
        }

        onExited: function(exitCode) {
            if (root.taskBusy) {
                root.taskBusy = false;
                if (exitCode !== 0 && root.pendingPasswordArchive.length === 0) {
                    root.showFeedback("La operación se detuvo (código " + exitCode + ").", "error");
                }
            }
        }
    }

    function loadPlaces() {
        if (placesProc.running) {
            return;
        }
        placesProc.command = [root.toolPath, "places"];
        placesProc.running = true;
    }

    function navigate(pathStr, pushHistory) {
        const target = (pathStr || "").trim() || root.homePath;
        if (pushHistory !== false && root.currentPath.length > 0 && root.currentPath !== target) {
            const nextBack = root.backStack.slice();
            nextBack.push(root.currentPath);
            if (nextBack.length > 50) {
                nextBack.shift();
            }
            root.backStack = nextBack;
            root.forwardStack = [];
        }
        root.filterQuery = "";
        root._runList(target);
    }

    function _runList(targetDir) {
        if (listProc.running) {
            listProc.running = false;
        }
        const args = [root.toolPath, "list", targetDir, "--sort", root.sortBy];
        if (root.showHidden) {
            args.push("--hidden");
        }
        if (root.sortDesc) {
            args.push("--desc");
        }
        root.loading = true;
        listProc.command = args;
        listProc.running = true;
    }

    function refresh() {
        if (root.currentPath.length > 0) {
            root._runList(root.currentPath);
        }
    }

    function goBack() {
        if (root.backStack.length === 0) {
            return;
        }
        const b = root.backStack.slice();
        const prev = b.pop();
        const f = root.forwardStack.slice();
        if (root.currentPath.length > 0) {
            f.push(root.currentPath);
            if (f.length > 50) {
                f.shift();
            }
        }
        root.backStack = b;
        root.forwardStack = f;
        root.filterQuery = "";
        root._runList(prev);
    }

    function goForward() {
        if (root.forwardStack.length === 0) {
            return;
        }
        const f = root.forwardStack.slice();
        const nxt = f.pop();
        const b = root.backStack.slice();
        if (root.currentPath.length > 0) {
            b.push(root.currentPath);
            if (b.length > 50) {
                b.shift();
            }
        }
        root.forwardStack = f;
        root.backStack = b;
        root.filterQuery = "";
        root._runList(nxt);
    }

    function goUp() {
        if (root.currentPath && root.currentPath !== "/") {
            navigate(root.parentPath || "/", true);
        }
    }

    function toggleHidden() {
        root.showHidden = !root.showHidden;
        refresh();
    }

    function setSort(key) {
        if (root.sortBy === key) {
            root.sortDesc = !root.sortDesc;
        } else {
            root.sortBy = key;
            root.sortDesc = false;
        }
        refresh();
    }

    function toggleViewMode() {
        root.zoomLevel = (root.zoomLevel === 0) ? 2 : 0;
    }

    function zoomIn() {
        if (root.zoomLevel < 4) {
            root.zoomLevel += 1;
        }
    }

    function zoomOut() {
        if (root.zoomLevel > 0) {
            root.zoomLevel -= 1;
        }
    }

    function resetZoom() {
        root.zoomLevel = 0;
    }

    function isSelected(pathStr) {
        return root.selectedPaths.indexOf(pathStr) !== -1;
    }

    function selectSingle(pathStr, idx) {
        root.selectedPaths = pathStr ? [pathStr] : [];
        if (idx !== undefined && idx >= 0) {
            root.focusIndex = idx;
            root.anchorIndex = idx;
        } else {
            root.focusIndex = -1;
            root.anchorIndex = -1;
        }
    }

    function toggleSelect(pathStr, idx) {
        if (!pathStr) return;
        const arr = root.selectedPaths.slice();
        const pos = arr.indexOf(pathStr);
        if (pos >= 0) {
            arr.splice(pos, 1);
        } else {
            arr.push(pathStr);
        }
        root.selectedPaths = arr;
        if (idx !== undefined && idx >= 0) {
            root.focusIndex = idx;
            if (root.anchorIndex < 0) root.anchorIndex = idx;
        }
    }

    function selectRangeTo(targetIdx) {
        const list = root.filteredItems || [];
        if (list.length === 0 || targetIdx < 0 || targetIdx >= list.length) return;
        const anchor = (root.anchorIndex >= 0 && root.anchorIndex < list.length)
            ? root.anchorIndex
            : ((root.focusIndex >= 0 && root.focusIndex < list.length) ? root.focusIndex : 0);
        root.anchorIndex = anchor;
        root.focusIndex = targetIdx;
        const lo = Math.min(anchor, targetIdx);
        const hi = Math.max(anchor, targetIdx);
        const out = [];
        for (let i = lo; i <= hi; ++i) {
            if (list[i] && list[i].path) out.push(list[i].path);
        }
        root.selectedPaths = out;
    }

    function moveSelection(delta, extendSelection) {
        const list = root.filteredItems || [];
        if (list.length === 0) return -1;
        let nextIdx;
        if (root.focusIndex < 0) {
            nextIdx = delta >= 0 ? 0 : (list.length - 1);
        } else {
            nextIdx = Math.max(0, Math.min(list.length - 1, root.focusIndex + delta));
        }
        if (extendSelection) {
            selectRangeTo(nextIdx);
        } else {
            root.focusIndex = nextIdx;
            root.anchorIndex = nextIdx;
            root.selectedPaths = (list[nextIdx] && list[nextIdx].path) ? [list[nextIdx].path] : [];
        }
        return nextIdx;
    }

    function deletePermanentPaths(paths) {
        if (!paths || paths.length === 0 || opProc.running) {
            return;
        }
        root._pendingOpLabel = "Eliminado permanentemente";
        const cmd = [root.toolPath, "delete-permanent", "--"];
        for (let i = 0; i < paths.length; ++i) {
            cmd.push(paths[i]);
        }
        opProc.command = cmd;
        opProc.running = true;
    }

    function selectAll() {
        const list = root.filteredItems || [];
        const out = [];
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].path) {
                out.push(list[i].path);
            }
        }
        root.selectedPaths = out;
    }

    function openItem(item) {
        if (!item || !item.path) {
            return;
        }
        if (item.isDir) {
            navigate(item.path, true);
            return;
        }
        if (opProc.running) {
            return;
        }
        root._pendingOpLabel = "";
        opProc.command = [root.toolPath, "open", "--", item.path];
        opProc.running = true;
    }

    function openExecutableConfirmed(pathStr) {
        root.pendingExecPath = "";
        root.pendingExecName = "";
        if (!pathStr || opProc.running) {
            return;
        }
        root._pendingOpLabel = "";
        opProc.command = [root.toolPath, "open", "--allow-text", "--", pathStr];
        opProc.running = true;
    }

    function createFolder(name) {
        if (!name || opProc.running) {
            return;
        }
        root._pendingOpLabel = "Carpeta creada";
        opProc.command = [root.toolPath, "mkdir", "--parent", root.currentPath, "--name", name];
        opProc.running = true;
    }

    function renamePath(pathStr, newName) {
        if (!pathStr || !newName || opProc.running) {
            return;
        }
        root._pendingOpLabel = "Renombrado";
        opProc.command = [root.toolPath, "rename", "--path", pathStr, "--new-name", newName];
        opProc.running = true;
    }

    function copySelected() {
        if (root.selectedPaths.length === 0) return;
        root.clipboardPaths = root.selectedPaths.slice();
        root.clipboardMode = "copy";
        root.showFeedback("Copiado al portapapeles (" + root.clipboardPaths.length + ")", "info");
    }

    function cutSelected() {
        if (root.selectedPaths.length === 0) return;
        root.clipboardPaths = root.selectedPaths.slice();
        root.clipboardMode = "cut";
        root.showFeedback("Cortado (" + root.clipboardPaths.length + ")", "info");
    }

    function paste() {
        if (root.clipboardPaths.length === 0 || !root.clipboardMode || opProc.running) {
            return;
        }
        const sub = root.clipboardMode === "cut" ? "move" : "copy";
        root._pendingOpLabel = root.clipboardMode === "cut" ? "Movido aquí" : "Pegado aquí";
        const cmd = [root.toolPath, sub, "--dest", root.currentPath, "--"];
        for (let i = 0; i < root.clipboardPaths.length; ++i) {
            cmd.push(root.clipboardPaths[i]);
        }
        if (root.clipboardMode === "cut") {
            root.clipboardPaths = [];
            root.clipboardMode = "";
        }
        opProc.command = cmd;
        opProc.running = true;
    }

    function trashPaths(paths) {
        if (!paths || paths.length === 0 || opProc.running) {
            return;
        }
        root._pendingOpLabel = "Movido a la papelera";
        const cmd = [root.toolPath, "trash", "--"];
        for (let i = 0; i < paths.length; ++i) {
            cmd.push(paths[i]);
        }
        opProc.command = cmd;
        opProc.running = true;
    }

    function restoreTrashPaths(paths) {
        if (!paths || paths.length === 0 || opProc.running) {
            return;
        }
        root._pendingOpLabel = "Restaurado";
        const cmd = [root.toolPath, "restore-trash", "--"];
        for (let i = 0; i < paths.length; ++i) {
            cmd.push(paths[i]);
        }
        opProc.command = cmd;
        opProc.running = true;
    }

    function emptyTrash() {
        if (opProc.running) {
            return;
        }
        root._pendingOpLabel = "Papelera vaciada";
        opProc.command = [root.toolPath, "empty-trash"];
        opProc.running = true;
    }

    function copyPathToClipboard(pathStr) {
        if (!pathStr) return;
        Quickshell.execDetached(["wl-copy", "--", String(pathStr)]);
        root.showFeedback("Ruta copiada", "info");
    }

    function extractArchive(archivePath, destDir, password) {
        if (!archivePath || root.taskBusy) {
            return;
        }
        const dest = (destDir && destDir.length > 0) ? destDir : root.currentPath;
        root._pendingTaskArchive = archivePath;
        root._pendingTaskDest = dest;
        root._pendingTaskPassword = password || "";
        root.taskBusy = true;
        root.taskProgress = 0;
        root.taskLabel = "Extrayendo";
        root.taskCurrentItem = "";
        const cmd = [root.toolPath, "extract", "--dest", dest];
        if (password && password.length > 0) {
            cmd.push("--password-stdin");
        }
        taskProc.stdinEnabled = true;
        cmd.push("--", archivePath);
        taskProc.command = cmd;
        taskProc.running = true;
    }

    function compressPaths(paths, zipName) {
        if (!paths || paths.length === 0 || root.taskBusy) {
            return;
        }
        root.taskBusy = true;
        root.taskProgress = 0;
        root.taskLabel = "Comprimiendo";
        root.taskCurrentItem = "";
        taskProc.stdinEnabled = false;
        const cmd = [root.toolPath, "compress", "--dest", root.currentPath];
        if (zipName && zipName.trim().length > 0) {
            cmd.push("--name", zipName.trim());
        }
        cmd.push("--");
        for (let i = 0; i < paths.length; ++i) {
            cmd.push(paths[i]);
        }
        taskProc.command = cmd;
        taskProc.running = true;
    }

    function cancelTask() {
        if (taskProc.running) {
            taskProc.signal(15);
        }
        root.taskBusy = false;
    }

    function formatSize(bytes) {
        const n = Number(bytes) || 0;
        if (n < 1024) return n + " B";
        if (n < 1024 * 1024) return (n / 1024).toFixed(1) + " KB";
        if (n < 1024 * 1024 * 1024) return (n / (1024 * 1024)).toFixed(1) + " MB";
        return (n / (1024 * 1024 * 1024)).toFixed(2) + " GB";
    }

    function formatMtime(epochSec) {
        const s = Number(epochSec) || 0;
        if (s <= 0) return "";
        const d = new Date(s * 1000);
        const day = d.getDate() < 10 ? ("0" + d.getDate()) : String(d.getDate());
        const mon = (d.getMonth() + 1) < 10 ? ("0" + (d.getMonth() + 1)) : String(d.getMonth() + 1);
        const hr = d.getHours() < 10 ? ("0" + d.getHours()) : String(d.getHours());
        const mn = d.getMinutes() < 10 ? ("0" + d.getMinutes()) : String(d.getMinutes());
        return day + "/" + mon + " " + hr + ":" + mn;
    }

    function iconForCategory(cat) {
        if (cat === "folder") return "folder";
        if (cat === "archive") return "file-archive";
        if (cat === "image") return "image";
        if (cat === "video") return "film";
        if (cat === "audio") return "music";
        if (cat === "code") return "code";
        if (cat === "text") return "file-text";
        return "file";
    }
}
