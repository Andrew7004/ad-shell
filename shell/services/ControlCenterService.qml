pragma Singleton
import QtQuick
import Quickshell

QtObject {
    id: root

    // Active centered popover: "" | "control" | "weather" | "notifications" | "media" | "monitor"
    property string activePopover: ""
    // Active inline sub-view inside ControlCenterPopover: "" | "wifi" | "bluetooth" | "audio"
    property string activeSubView: ""
    // SystemTray overflow menu & tray context menu state (shared with PopoverBackdrop)
    property bool trayOverflowOpen: false
    property var trayOverflowScreen: null
    property bool trayMenuOpen: false
    property var trayMenuHandle: null
    property string trayMenuTitle: ""
    property real trayMenuAnchorX: 0
    property var trayMenuScreen: null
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

    function showPopover(name, subView) {
        if (name !== "control" && name !== "weather" && name !== "notifications" && name !== "media" && name !== "monitor") {
            return;
        }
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
    }

    function toggleTrayOverflow(screenObj) {
        const nextOpen = !trayOverflowOpen;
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
