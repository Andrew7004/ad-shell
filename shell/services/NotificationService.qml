pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "../theme"
import "../i18n"

QtObject {
    id: root

    readonly property int maxVisible: 4
    readonly property int maxHistory: 40
    property int defaultTimeoutMs: 5000

    property int nextInternalId: -1
    property var toasts: []
    property var history: []
    property int unreadCount: 0

    // Live bell center coordinates in screen space (updated reactively by TopBar)
    property real bellAnchorX: 1280
    property real bellAnchorY: 30
    property real barWidth: 760
    readonly property string layoutToolPath: {
        const base = (Quickshell.env("KJ_SCRIPTS_DIR") || "").trim()
            || ((Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config")) + "/kj-shell/scripts");
        return base + "/kj-layout-tool";
    }

    signal toastExpiring(int entryId)
    signal bellAbsorbed()

    function notifyBellAbsorbed() {
        bellAbsorbed();
    }

    function _recomputeUnread() {
        let count = 0;
        for (let i = 0; i < root.history.length; ++i) {
            if (root.history[i] && !root.history[i].read) {
                count++;
            }
        }
        root.unreadCount = count;
    }

    // 3-tier semantic notification classifier: "normal" | "warning" (alert) | "error"
    function classifyLevel(isCriticalUrgency, summary, body, opts) {
        const o = opts || {};
        if (o.level === "error" || o.level === "warning" || o.level === "normal") {
            return o.level;
        }
        if (o.critical === true) {
            return "error";
        }
        const text = ((summary || "") + " " + (body || "")).toLowerCase();
        const hasErrorCue = text.indexOf("error") !== -1
            || text.indexOf("failed") !== -1
            || text.indexOf("failure") !== -1
            || text.indexOf("falló") !== -1
            || text.indexOf("fallo") !== -1
            || text.indexOf("crash") !== -1
            || text.indexOf("denied") !== -1
            || text.indexOf("denegado") !== -1
            || text.indexOf("no se pudo") !== -1;
        const hasWarningCue = text.indexOf("warning") !== -1
            || text.indexOf("advertencia") !== -1
            || text.indexOf("alerta") !== -1
            || text.indexOf("alert") !== -1
            || text.indexOf("sin conexión") !== -1
            || text.indexOf("offline") !== -1
            || text.indexOf("batería baja") !== -1
            || text.indexOf("low battery") !== -1;

        if (isCriticalUrgency) {
            return hasErrorCue ? "error" : "warning";
        }
        if (hasWarningCue) {
            return "warning";
        }
        return "normal";
    }

    function _archiveEntry(entry, markRead) {
        if (!entry) {
            return;
        }
        const archived = {
            id: entry.id,
            notification: entry.notification || null,
            appName: entry.appName || "",
            desktopEntry: entry.desktopEntry || "",
            summary: entry.summary || "",
            body: entry.body || "",
            level: entry.level || (entry.critical ? "error" : "normal"),
            critical: Boolean(entry.critical),
            openPath: entry.openPath || "",
            openFilesDir: entry.openFilesDir || "",
            openFilesDevice: entry.openFilesDevice || "",
            timestamp: entry.timestamp || Date.now(),
            read: Boolean(markRead)
        };
        const nextHist = root.history.filter(function(h) {
            return h && h.id !== archived.id;
        });
        nextHist.unshift(archived);
        if (nextHist.length > root.maxHistory) {
            nextHist.length = root.maxHistory;
        }
        root.history = nextHist;
        root._recomputeUnread();
    }

    property NotificationServer server: NotificationServer {
        keepOnReload: false
        bodySupported: true
        actionsSupported: true

        onNotification: function(notification) {
            if (!notification) {
                return;
            }

            notification.tracked = true;

            const isCriticalUrgency = notification.urgency === NotificationUrgency.Critical;
            const level = root.classifyLevel(isCriticalUrgency, notification.summary, notification.body, null);
            let timeoutMs = root.defaultTimeoutMs;
            if (notification.expireTimeout > 0) {
                timeoutMs = Math.max(1500, Math.min(15000, Math.round(notification.expireTimeout * 1000)));
            }

            const now = Date.now();
            let deskEntry = "";
            try {
                if (notification.desktopEntry) {
                    deskEntry = String(notification.desktopEntry);
                } else if (notification.hints && notification.hints["desktop-entry"]) {
                    deskEntry = String(notification.hints["desktop-entry"]);
                }
            } catch (err) {
                deskEntry = "";
            }
            const entry = {
                id: notification.id,
                notification: notification,
                appName: notification.appName || "",
                desktopEntry: deskEntry,
                summary: notification.summary || "",
                body: notification.body || "",
                level: level,
                critical: level === "error",
                openPath: "",
                timestamp: now,
                absorbing: false,
                expiresAt: now + timeoutMs
            };

            // While locked, archive directly to history without mounting toasts or running expiryTimer
            if (LockService.locked) {
                root._archiveEntry(entry, false);
                return;
            }

            const next = root.toasts.filter(function(item) {
                return item.id !== entry.id;
            });
            next.unshift(entry);
            while (next.length > root.maxVisible) {
                const dropped = next.pop();
                if (dropped) {
                    if (dropped.notification) {
                        try {
                            dropped.notification.expire();
                        } catch (err) {
                            // Notification object may already be invalidated
                        }
                    }
                    root._archiveEntry(dropped, ControlCenterService.activePopover === "notifications");
                }
            }

            root.toasts = next;
            root.scheduleNextExpiry();
            SoundService.play(level === "normal" ? "notify" : "alert");
        }
    }

    // Single-shot timer only active while toasts are visible (0% idle CPU)
    property Timer expiryTimer: Timer {
        repeat: false
        onTriggered: root.pruneExpired()
    }

    function scheduleNextExpiry() {
        const now = Date.now();
        let soonest = 0;

        for (let i = 0; i < root.toasts.length; ++i) {
            const item = root.toasts[i];
            if (item && !item.absorbing && !item.paused && item.expiresAt > 0) {
                const remaining = item.expiresAt - now;
                if (remaining <= 0) {
                    pruneExpired();
                    return;
                }
                if (soonest === 0 || remaining < soonest) {
                    soonest = remaining;
                }
            }
        }

        if (soonest > 0) {
            expiryTimer.interval = Math.max(100, soonest);
            expiryTimer.restart();
        } else {
            expiryTimer.stop();
        }
    }

    function pauseToast(entryId) {
        const now = Date.now();
        let changed = false;
        for (let i = 0; i < root.toasts.length; ++i) {
            const item = root.toasts[i];
            if (item && item.id === entryId && !item.absorbing && !item.paused && item.expiresAt > 0) {
                item.remainingMs = Math.max(400, item.expiresAt - now);
                item.paused = true;
                item.expiresAt = 0;
                changed = true;
                break;
            }
        }
        if (changed) {
            scheduleNextExpiry();
        }
    }

    function resumeToast(entryId) {
        let changed = false;
        for (let i = 0; i < root.toasts.length; ++i) {
            const item = root.toasts[i];
            if (item && item.id === entryId && !item.absorbing && item.paused) {
                item.paused = false;
                item.expiresAt = Date.now() + Math.max(400, item.remainingMs || root.defaultTimeoutMs);
                changed = true;
                break;
            }
        }
        if (changed) {
            scheduleNextExpiry();
        }
    }

    function pruneExpired() {
        const now = Date.now();
        const expiredIds = [];
        const kept = [];

        for (let i = 0; i < root.toasts.length; ++i) {
            const item = root.toasts[i];
            if (!item) {
                continue;
            }
            if (!item.absorbing && item.expiresAt > 0 && item.expiresAt <= now) {
                if (Theme.motionLevel === "off") {
                    if (item.notification) {
                        try {
                            item.notification.expire();
                        } catch (err) {
                            // Already invalidated
                        }
                    }
                    const isPopoverOpen = ControlCenterService.activePopover === "notifications";
                    root._archiveEntry(item, isPopoverOpen);
                    if (!isPopoverOpen) {
                        root.notifyBellAbsorbed();
                    }
                } else {
                    item.absorbing = true;
                    item.expiresAt = 0;
                    kept.push(item);
                    expiredIds.push(item.id);
                }
            } else {
                kept.push(item);
            }
        }

        if (Theme.motionLevel === "off") {
            root.toasts = kept;
        }
        scheduleNextExpiry();

        for (let j = 0; j < expiredIds.length; ++j) {
            root.toastExpiring(expiredIds[j]);
        }
    }

    function completeAbsorption(entryId) {
        const kept = [];
        let absorbed = null;
        for (let i = 0; i < root.toasts.length; ++i) {
            const item = root.toasts[i];
            if (item && item.id === entryId) {
                absorbed = item;
            } else if (item) {
                kept.push(item);
            }
        }
        root.toasts = kept;
        if (absorbed) {
            if (absorbed.notification) {
                try {
                    absorbed.notification.expire();
                } catch (err) {
                    // Already invalidated
                }
            }
            const isPopoverOpen = ControlCenterService.activePopover === "notifications";
            root._archiveEntry(absorbed, isPopoverOpen);
            if (!isPopoverOpen) {
                root.notifyBellAbsorbed();
            }
        }
        scheduleNextExpiry();
    }

    function notify(appName, summary, body, options) {
        const opts = options || {};
        const level = root.classifyLevel(Boolean(opts.critical), summary, body, opts);
        const timeoutMs = opts.timeoutMs > 0 ? opts.timeoutMs : root.defaultTimeoutMs;
        const entryId = root.nextInternalId--;
        const now = Date.now();

        const entry = {
            id: entryId,
            notification: null,
            appName: appName || "",
            desktopEntry: opts.desktopEntry || "",
            summary: summary || "",
            body: body || "",
            level: level,
            critical: level === "error",
            openPath: opts.openPath || "",
            openFilesDir: opts.openFilesDir || "",
            openFilesDevice: opts.openFilesDevice || "",
            timestamp: now,
            absorbing: false,
            expiresAt: now + timeoutMs
        };

        if (LockService.locked) {
            root._archiveEntry(entry, false);
            return;
        }

        const next = root.toasts.slice();
        next.unshift(entry);
        while (next.length > root.maxVisible) {
            const dropped = next.pop();
            if (dropped) {
                if (dropped.notification) {
                    try {
                        dropped.notification.expire();
                    } catch (err) {
                        // Already invalidated
                    }
                }
                root._archiveEntry(dropped, ControlCenterService.activePopover === "notifications");
            }
        }
        root.toasts = next;
        root.scheduleNextExpiry();
        if (!opts.silent) {
            SoundService.play(level === "normal" ? "notify" : "alert");
        }
    }

    function flushToastsOnLock() {
        expiryTimer.stop();
        if (root.toasts.length === 0) {
            return;
        }
        const pending = root.toasts.slice();
        root.toasts = [];
        for (let i = 0; i < pending.length; ++i) {
            const item = pending[i];
            if (!item) {
                continue;
            }
            if (item.notification) {
                try {
                    item.notification.expire();
                } catch (err) {
                    // Already invalidated
                }
            }
            root._archiveEntry(item, false);
        }
    }

    function activateNotification(entry) {
        if (!entry) {
            return;
        }
        if (entry.openFilesDevice && entry.openFilesDevice.length > 0) {
            FilesService.openDeviceByPath(entry.openFilesDevice);
        } else if (entry.openFilesDir && entry.openFilesDir.length > 0) {
            FilesService.openWindow(entry.openFilesDir);
        } else if (entry.openPath && entry.openPath.length > 0 && entry.openPath.charAt(0) === "/") {
            if (MediaService.isSupportedMediaPath(entry.openPath)) {
                MediaService.openMedia(entry.openPath, null);
            } else {
                Quickshell.execDetached(["xdg-open", "--", entry.openPath]);
            }
        } else {
            // Invoke live DBus "default" action when still tracked (opens specific tab/chat)
            if (entry.notification && entry.notification.actions) {
                try {
                    const acts = entry.notification.actions;
                    for (let i = 0; i < acts.length; ++i) {
                        if (acts[i] && acts[i].identifier === "default") {
                            acts[i].invoke();
                            break;
                        }
                    }
                } catch (err) {
                    // Notification may already have expired
                }
            }
            // Focus matching source app window via kj-layout-tool (restoring if minimized / switching ws)
            Quickshell.execDetached([
                root.layoutToolPath, "focus-app",
                "--desktop=" + (entry.desktopEntry || ""),
                "--app=" + (entry.appName || ""),
                "--summary=" + (entry.summary || "")
            ]);
        }

        // Mark read in history if present
        let histChanged = false;
        const nextHist = [];
        for (let i = 0; i < root.history.length; ++i) {
            const h = root.history[i];
            if (h && h.id === entry.id && !h.read) {
                histChanged = true;
                nextHist.push(Object.assign({}, h, { read: true }));
            } else if (h) {
                nextHist.push(h);
            }
        }
        if (histChanged) {
            root.history = nextHist;
            root._recomputeUnread();
        }
        dismiss(entry.id);
    }

    function activate(entry) {
        activateNotification(entry);
    }

    function dismiss(entryId) {
        const kept = [];
        for (let i = 0; i < root.toasts.length; ++i) {
            const item = root.toasts[i];
            if (item && item.id === entryId) {
                if (item.notification) {
                    try {
                        item.notification.dismiss();
                    } catch (err) {
                        // Already invalidated
                    }
                }
            } else if (item) {
                kept.push(item);
            }
        }
        root.toasts = kept;
        scheduleNextExpiry();
    }

    function markAllRead() {
        if (root.unreadCount === 0) {
            return;
        }
        const updated = [];
        for (let i = 0; i < root.history.length; ++i) {
            const h = root.history[i];
            if (h) {
                updated.push(Object.assign({}, h, { read: true }));
            }
        }
        root.history = updated;
        root.unreadCount = 0;
    }

    function removeHistoryItem(entryId) {
        root.history = root.history.filter(function(h) {
            return h && h.id !== entryId;
        });
        root._recomputeUnread();
    }

    function clearHistory() {
        root.history = [];
        root.unreadCount = 0;
    }

    function formatTimestamp(ts) {
        const d = new Date(ts || Date.now());
        return Strings.formatTime(d, SettingsService.clock24h);
    }
}
