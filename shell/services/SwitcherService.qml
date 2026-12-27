pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Persistent MRU Alt+Tab Switcher service (0% idle CPU; owns post-unmap focus commit Process)
QtObject {
    id: root

    property bool open: false
    property var items: []          // Immutable MRU snapshot frozen on open
    property int selectedIndex: 0
    property double openedAtMs: 0
    property bool sessionHandled: false
    property string pendingTargetId: ""

    readonly property string layoutToolPath: UmbrielService.layoutToolPath

    // Persistent Process (never destroyed when WindowSwitcherOverlay Loader unmounts)
    property Process focusProc: Process {}

    // Strict post-unmap one-shot timer (30ms, 0% idle CPU):
    // lets Umbriel release WlrKeyboardFocus.Exclusive and unmap kj-switcher before focusing target
    property Timer focusCommitTimer: Timer {
        interval: 30
        repeat: false
        running: false
        onTriggered: {
            const wid = root.pendingTargetId;
            root.pendingTargetId = "";
            if (!wid || wid.length === 0) {
                return;
            }
            if (root.focusProc.running) {
                root.focusProc.running = false;
            }
            root.focusProc.command = [root.layoutToolPath, "focus-window", String(wid)];
            root.focusProc.running = true;
        }
    }

    // Prune closed windows from frozen snapshot without ever reordering it while open
    property Connections winCloseWatch: Connections {
        target: UmbrielService
        enabled: root.open
        function onAllWindowsByIdChanged() {
            if (!root.open || !root.items || root.items.length === 0) {
                return;
            }
            const byId = UmbrielService.allWindowsById || {};
            const filtered = [];
            for (let i = 0; i < root.items.length; ++i) {
                const it = root.items[i];
                if (it && it.id && byId[it.id]) {
                    filtered.push(it);
                }
            }
            if (filtered.length !== root.items.length) {
                if (filtered.length === 0) {
                    root.cancel();
                } else {
                    root.items = filtered;
                    if (root.selectedIndex >= filtered.length) {
                        root.selectedIndex = filtered.length - 1;
                    }
                }
            }
        }
    }

    function _freezeSnapshot(rawList) {
        const snap = [];
        for (let i = 0; i < rawList.length; ++i) {
            const w = rawList[i];
            if (!w || !w.id) continue;
            snap.push({
                id: String(w.id),
                appId: String(w.appId || ""),
                appName: String(w.appName || ""),
                title: String(w.title || ""),
                iconPath: String(w.iconPath || ""),
                svgIcon: String(w.svgIcon || ""),
                minimized: Boolean(w.minimized),
                workspace: String(w.workspace || "")
            });
        }
        return snap;
    }

    function step(delta) {
        if (!root.open) {
            focusCommitTimer.stop();
            root.pendingTargetId = "";

            ControlCenterService.hide();
            LauncherService.hide();
            CaptureService.close();

            const live = UmbrielService.mruWindowsForActiveWorkspace();
            const snap = _freezeSnapshot(live || []);
            if (snap.length === 0) {
                return;
            }
            if (snap.length === 1) {
                root.pendingTargetId = snap[0].id;
                focusCommitTimer.restart();
                return;
            }

            root.sessionHandled = false;
            root.items = snap;
            root.selectedIndex = delta > 0 ? 1 : (snap.length - 1);
            root.openedAtMs = Date.now();
            root.open = true;
            return;
        }

        if (root.sessionHandled) {
            return;
        }
        const n = root.items.length;
        if (n <= 0) {
            return;
        }
        root.selectedIndex = ((root.selectedIndex + delta) % n + n) % n;
    }

    function next() {
        step(1);
    }

    function prev() {
        step(-1);
    }

    function confirmIndex(idx) {
        if (!root.open || root.sessionHandled) {
            return;
        }
        root.sessionHandled = true;
        const list = root.items || [];
        const targetIdx = (idx >= 0 && idx < list.length) ? idx : root.selectedIndex;
        const targetId = (targetIdx >= 0 && targetIdx < list.length && list[targetIdx])
            ? String(list[targetIdx].id || "")
            : "";

        // 1. Unmap overlay & release WlrKeyboardFocus.Exclusive first
        root.open = false;
        root.items = [];
        root.selectedIndex = 0;

        // 2. Focus target after 30ms unmap settle so compositor grab never overrides it
        if (targetId.length > 0) {
            root.pendingTargetId = targetId;
            focusCommitTimer.restart();
        }
    }

    function confirm() {
        confirmIndex(root.selectedIndex);
    }

    function cancel() {
        if (!root.open || root.sessionHandled) {
            return;
        }
        root.sessionHandled = true;
        focusCommitTimer.stop();
        root.pendingTargetId = "";
        root.open = false;
        root.items = [];
        root.selectedIndex = 0;
    }
}
