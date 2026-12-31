pragma Singleton
import QtQuick
import Quickshell
import "../theme"

QtObject {
    id: root

    // Active centered popover: "" | "control" | "weather" | "notifications" | "media" | "monitor"
    property string activePopover: ""
    // Active inline sub-view inside ControlCenterPopover: "" | "wifi" | "bluetooth" | "audio"
    property string activeSubView: ""
    // SystemTray overflow menu & tray context menu state (shared with PopoverBackdrop)
    property bool trayOverflowOpen: false
    property var trayOverflowScreen: null
    // Center (bar coordinates) of the overflow button, or -1: the menu then sits at the right edge
    property real trayOverflowAnchorX: -1
    property bool trayMenuOpen: false
    property var trayMenuHandle: null
    property string trayMenuTitle: ""
    property real trayMenuAnchorX: 0
    property var trayMenuScreen: null

    // Right-click menu of an app in the bar's window strip
    property bool appMenuOpen: false
    property string appMenuKind: "app"   // "app" | "folder"
    property string appMenuFolderId: ""  // folder the app is in, or the folder itself
    property string appMenuAppId: ""
    property string appMenuEntryId: ""
    property string appMenuWindowId: ""
    property string appMenuTitle: ""
    property real appMenuAnchorX: 0
    property var appMenuScreen: null
    // SettingsWindow state (840x600 centered modal with transient blurred backdrop)
    property bool settingsOpen: false
    property string settingsTab: "system"
    // Live 3-island horizontal bounds (used by PopoverBackdrop inverse mask so gaps between islands dismiss popovers)
    property real barBandY: 8
    property real barBandH: 40
    property real leftIslandX: 14
    property real leftIslandW: 0
    property real centerIslandX: 0
    property real centerIslandW: 0
    property real rightIslandX: 0
    property real rightIslandW: 0

    readonly property bool open: activePopover.length > 0

    // Horizontal center (bar coordinates) of the button that opened the popover, or -1 when it
    // was opened without one (IPC, keyboard): popovers then keep their default position
    property real popoverAnchorX: -1
    property bool _anchorPending: false

    // Monitor the popovers open on: the one under the bar button that opened them, otherwise the
    // monitor of the focused workspace. Popover windows are kept between opens, so they need it
    // set explicitly (a new surface used to land on the focused output by itself).
    property var popoverScreen: null

    // Bumped when the set of screens changes (monitor plugged or unplugged, or all outputs gone for a
    // moment around suspend). The compositor destroys a layer surface whose output disappears, so the
    // menus that keep their window between opens drop it and build a new one on their next open.
    property int screensEpoch: 0
    property Connections _screensWatch: Connections {
        target: Quickshell
        function onScreensChanged() {
            root.screensEpoch += 1;
        }
    }
    property var _anchorScreen: null

    function _screenNamed(name) {
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; ++i) {
            if (screens[i] && screens[i].name === name) {
                return screens[i];
            }
        }
        return null;
    }

    function focusedScreen() {
        const ws = UmbrielService.workspaces;
        for (let i = 0; i < ws.length; ++i) {
            if (ws[i] && ws[i].focused) {
                const s = _screenNamed(ws[i].output);
                if (s) {
                    return s;
                }
            }
        }
        return popoverScreen || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null);
    }

    function togglePopoverAt(name, item, screenObj) {
        if (item) {
            const p = item.mapToItem(null, item.width / 2, 0);
            popoverAnchorX = p.x;
            _anchorPending = true;
        }
        // The bar passes its own screen: a layer surface's global position is unknown on Wayland
        _anchorScreen = screenObj || null;
        togglePopover(name, "");
        _anchorScreen = null;
    }

    // Left edge for a popover of width w on a screen of width screenW: centered under its
    // button, kept inside the screen margins
    function popoverLeft(screenW, w, fallback) {
        if (popoverAnchorX < 0) {
            return fallback;
        }
        const minLeft = Theme.barSideMargin;
        const maxLeft = Math.max(minLeft, screenW - w - Theme.barSideMargin);
        return Math.round(Math.max(minLeft, Math.min(maxLeft, popoverAnchorX - w / 2)));
    }

    function showPopover(name, subView) {
        if (name !== "control" && name !== "weather" && name !== "notifications" && name !== "media" && name !== "monitor") {
            return;
        }
        if (!_anchorPending) {
            popoverAnchorX = -1;
        }
        _anchorPending = false;
        popoverScreen = _anchorScreen || focusedScreen();
        _anchorScreen = null;
        const prevPopover = activePopover;
        const prevSubView = activeSubView;
        const nextSub = (name === "control" && (subView === "wifi" || subView === "bluetooth" || subView === "audio"))
            ? subView
            : "";

        LauncherService.hide();
        CaptureService.close();
        SwitcherService.cancel();
        trayOverflowOpen = false;
        trayOverflowScreen = null;
        closeTrayMenu();

        if (prevPopover === "control" && prevSubView === "bluetooth" && (name !== "control" || nextSub !== "bluetooth")) {
            BluetoothService.stopScan();
        }

        activePopover = name;
        activeSubView = nextSub;

        if (name === "weather" && !WeatherService.hasData) {
            WeatherService.refresh();
        }
    }

    function openSubView(subView) {
        if (subView !== "wifi" && subView !== "bluetooth" && subView !== "audio") {
            return;
        }
        if (activePopover !== "control") {
            showPopover("control", subView);
            return;
        }
        if (activeSubView === "bluetooth" && subView !== "bluetooth") {
            BluetoothService.stopScan();
        }
        activeSubView = subView;
    }

    function closeSubView() {
        if (activeSubView === "bluetooth") {
            BluetoothService.stopScan();
        }
        activeSubView = "";
    }

    function togglePopover(name, subView) {
        const targetSub = (name === "control" && (subView === "wifi" || subView === "bluetooth" || subView === "audio"))
            ? subView
            : "";
        if (activePopover === name && activeSubView === targetSub) {
            hide();
        } else {
            showPopover(name, targetSub);
        }
    }

    function hide() {
        if (activeSubView === "bluetooth") {
            BluetoothService.stopScan();
        }
        activeSubView = "";
        activePopover = "";
        trayOverflowOpen = false;
        trayOverflowScreen = null;
        closeTrayMenu();
        closeAppMenu();
    }

    function toggleTrayOverflow(screenObj, anchorX) {
        const nextOpen = !trayOverflowOpen;
        trayOverflowAnchorX = (typeof anchorX === "number") ? anchorX : -1;
        hide();
        LauncherService.hide();
        CaptureService.close();
        SwitcherService.cancel();
        trayOverflowScreen = nextOpen ? (screenObj || null) : null;
        trayOverflowOpen = nextOpen;
    }

    function openTrayMenu(trayItem, anchorX, screenObj) {
        if (!trayItem || !trayItem.hasMenu || !trayItem.menu) {
            return;
        }
        if (trayMenuOpen && trayMenuHandle === trayItem.menu) {
            closeTrayMenu();
            return;
        }
        hide();
        LauncherService.hide();
        CaptureService.close();
        SwitcherService.cancel();
        trayMenuHandle = trayItem.menu;
        trayMenuTitle = (trayItem.title || trayItem.tooltipTitle || trayItem.id || "").trim();
        trayMenuAnchorX = anchorX;
        trayMenuScreen = screenObj || null;
        trayMenuOpen = true;
    }

    function closeTrayMenu() {
        trayMenuOpen = false;
        trayMenuHandle = null;
        trayMenuTitle = "";
        trayMenuScreen = null;
    }

    // info: { kind, appId, entryId, windowId, folderId, title }. A second right-click on the
    // same app or folder closes it.
    function openAppMenu(info, anchorX, screenObj) {
        if (!info) {
            return;
        }
        const kind = info.kind === "folder" ? "folder" : "app";
        const appId = String(info.appId || "");
        const folderId = String(info.folderId || "");
        if (appMenuOpen && appMenuKind === kind && appMenuAppId === appId
            && appMenuFolderId === folderId && appMenuWindowId === String(info.windowId || "")) {
            closeAppMenu();
            return;
        }
        hide();
        LauncherService.hide();
        CaptureService.close();
        SwitcherService.cancel();
        appMenuKind = kind;
        appMenuFolderId = folderId;
        appMenuAppId = appId;
        appMenuEntryId = String(info.entryId || "");
        appMenuWindowId = String(info.windowId || "");
        appMenuTitle = String(info.title || "");
        appMenuAnchorX = anchorX;
        appMenuScreen = screenObj || null;
        appMenuOpen = true;
    }

    function closeAppMenu() {
        appMenuOpen = false;
        appMenuScreen = null;
    }

    function closeAllPopovers() {
        hide();
        CaptureService.close();
        LauncherService.hide();
        SwitcherService.cancel();
    }

    function toggle(subView) {
        togglePopover("control", subView || "");
    }

    function openSettings(tabName) {
        hide();
        LauncherService.hide();
        CaptureService.close();
        SwitcherService.cancel();
        if (tabName && tabName.length > 0) {
            settingsTab = tabName;
        } else if (!settingsTab || settingsTab.length === 0) {
            settingsTab = "system";
        }
        settingsOpen = true;
        SettingsService.refreshSystemInfo();
    }

    function closeSettings() {
        settingsOpen = false;
    }

    function toggleSettings(tabName) {
        if (settingsOpen && (!tabName || tabName.length === 0 || settingsTab === tabName)) {
            closeSettings();
        } else {
            openSettings(tabName || "");
        }
    }

    function lock() {
        LockService.lock();
    }

    function suspend() {
        LockService.lockAndSuspend();
    }

    function logout() {
        hide();
        Quickshell.execDetached(["umbriel", "msg", "session-quit", "skip-confirmation"]);
    }

    function reboot() {
        hide();
        Quickshell.execDetached(["systemctl", "reboot"]);
    }

    function shutdown() {
        hide();
        Quickshell.execDetached(["systemctl", "poweroff"]);
    }
}
