import QtQml
import Quickshell
import Quickshell.Io
import "services"
import "components"
import "components/popovers"
import "components/settings"
import "components/files"
import "components/media"

ShellRoot {
    // Ensure idle/power monitors and auto-theme schedule stay instantiated for the full session
    readonly property var _powerServiceAnchor: PowerService

    IpcHandler {
        target: "launcher"

        function toggle(): void {
            if (LockService.locked) {
                return;
            }
            ControlCenterService.hide();
            CaptureService.close();
            LauncherService.toggle();
        }

        function open(): void {
            if (LockService.locked) {
                return;
            }
            ControlCenterService.hide();
            CaptureService.close();
            LauncherService.show();
        }

        function close(): void {
            LauncherService.hide();
        }
    }

    IpcHandler {
        target: "audio"

        function up(): void {
            AudioService.stepVolume(0.05);
        }

        function down(): void {
            AudioService.stepVolume(-0.05);
        }

        function mute(): void {
            AudioService.toggleMute(true);
        }
    }

    IpcHandler {
        target: "control"

        function toggle(): void {
            if (LockService.locked) {
                return;
            }
            ControlCenterService.toggle("");
        }

        function wifi(): void {
            if (LockService.locked) {
                return;
            }
            ControlCenterService.toggle("wifi");
        }

        function bluetooth(): void {
            if (LockService.locked) {
                return;
            }
            ControlCenterService.toggle("bluetooth");
        }

        function monitor(): void {
            if (LockService.locked) {
                return;
            }
            ControlCenterService.togglePopover("monitor");
        }
    }

    IpcHandler {
        target: "settings"

        function toggle(): void {
            if (LockService.locked) {
                return;
            }
            ControlCenterService.toggleSettings("");
        }

        function open(tabName: string): void {
            if (LockService.locked) {
                return;
            }
            ControlCenterService.openSettings(tabName || "system");
        }
    }

    IpcHandler {
        target: "lock"

        function lock(): void {
            LockService.lock();
        }

        function suspend(): void {
            LockService.lockAndSuspend();
        }
    }

    IpcHandler {
        target: "capture"

        function toggle(): void {
            if (LockService.locked) {
                return;
            }
            CaptureService.toggle();
        }

        function open(): void {
            if (LockService.locked) {
                return;
            }
            CaptureService.open();
        }

        function close(): void {
            CaptureService.close();
        }
    }

    IpcHandler {
        target: "switcher"

        function next(): void {
            if (LockService.locked) {
                return;
            }
            SwitcherService.next();
        }

        function prev(): void {
            if (LockService.locked) {
                return;
            }
            SwitcherService.prev();
        }

        function cancel(): void {
            SwitcherService.cancel();
        }
    }

    IpcHandler {
        target: "files"

        function toggle(): void {
            if (LockService.locked) {
                return;
            }
            ControlCenterService.hide();
            FilesService.toggleWindow("");
        }

        function open(path: string): void {
            if (LockService.locked) {
                return;
            }
            ControlCenterService.hide();
            FilesService.openWindow(path || "");
        }

        // Another Files window (the primary one if Files is closed)
        function newWindow(path: string): void {
            if (LockService.locked) {
                return;
            }
            ControlCenterService.hide();
            FilesService.newWindow(path || "");
        }

        // Open the folder holding a file with that file selected (kj-file-manager1 ShowItems)
        function reveal(path: string): void {
            if (LockService.locked) {
                return;
            }
            ControlCenterService.hide();
            FilesService.revealItem(path || "");
        }

        // Called by kj-portal-filechooser for xdg-desktop-portal FileChooser requests
        function pick(request: string): void {
            ControlCenterService.hide();
            FilesService.startPicker(request);
        }
    }

    IpcHandler {
        target: "media"

        function open(path: string): void {
            if (LockService.locked) {
                return;
            }
            if (path && path.length > 0) {
                MediaService.openMedia(path, null);
            }
        }

        function close(): void {
            MediaService.close();
        }
    }

    IpcHandler {
        target: "recorder"

        function toggle(): void {
            if (LockService.locked) {
                return;
            }
            RecorderService.toggle();
        }

        function start(): void {
            if (LockService.locked) {
                return;
            }
            RecorderService.start();
        }

        function stop(): void {
            if (LockService.locked) {
                return;
            }
            RecorderService.stop();
        }
    }

    IpcHandler {
        target: "shell"

        function reload(): void {
            if (LockService.locked) {
                return;
            }
            ControlCenterService.hide();
            LauncherService.hide();
            CaptureService.close();
            Quickshell.execDetached([
                SettingsService.helperPath,
                "reload-shell",
                SettingsService.umbrielConfigPath
            ]);
        }
    }

    WallpaperLayer {}

    Variants {
        model: Quickshell.screens

        delegate: TopBar {
            required property var modelData
            screen: modelData
        }
    }

    PopoverBackdrop {}
    AppLauncher {}
    WindowSwitcherOverlay {}
    ControlCenterPopover {}
    WeatherPopover {}
    MediaPopover {}
    SystemMonitorPopover {}
    NotificationsPopover {}
    TrayContextMenu {}
    BarAppMenu {}
    SettingsWindow {}
    FilesWindow {}
    // Extra Files windows (Ctrl+N / "Open in new window"), each with its own state
    Instantiator {
        model: FilesService.extraWindows
        delegate: FilesWindow {
            id: extraFiles
            readonly property string startPath: model.startPath
            wid: model.wid
            fs: FilesState {
                clipboardPaths: FilesService.clipboardPaths
                clipboardMode: FilesService.clipboardMode
            }
            Component.onCompleted: extraFiles.fs.openWindow(extraFiles.startPath)
        }
    }
    MediaViewerWindow {}
    CapturePopover {}
    CaptureOverlay {}
    CaptureFeedbackOverlay {}
    VolumeOsd {}
    NotificationOverlay {}
    LockScreen {}
}
