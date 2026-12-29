pragma Singleton
import QtQuick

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

    function _removeWindow(wid) {
        for (let i = 0; i < svc.extraWindows.count; ++i) {
            if (svc.extraWindows.get(i).wid === wid) {
                svc.extraWindows.remove(i);
                return;
            }
        }
    }
}
