import Quickshell
import Quickshell.Io
import "services"
import "components"
import "components/popovers"
import "components/settings"
import "components/files"
import "components/media"

ShellRoot {
    IpcHandler {
        target: "launcher"

        function toggle(): void {
            ControlCenterService.hide();
            CaptureService.close();
            LauncherService.toggle();
        }

        function open(): void {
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
            ControlCenterService.toggle("");
        }

        function wifi(): void {
            ControlCenterService.toggle("wifi");
        }

        function bluetooth(): void {
            ControlCenterService.toggle("bluetooth");
        }

        function monitor(): void {
            ControlCenterService.togglePopover("monitor");
        }
    }

    IpcHandler {
        target: "settings"

        function toggle(): void {
            ControlCenterService.toggleSettings("");
        }

        function open(tabName: string): void {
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
            CaptureService.toggle();
        }

        function open(): void {
            CaptureService.open();
        }

        function close(): void {
            CaptureService.close();
        }
    }

    IpcHandler {
        target: "switcher"

        function next(): void {
            SwitcherService.next();
        }

        function prev(): void {
            SwitcherService.prev();
        }

        function cancel(): void {
            SwitcherService.cancel();
        }
    }

    IpcHandler {
        target: "files"

        function toggle(): void {
            ControlCenterService.hide();
            FilesService.toggleWindow("");
        }

        function open(path: string): void {
            ControlCenterService.hide();
            FilesService.openWindow(path || "");
        }
    }

    IpcHandler {
        target: "media"

        function open(path: string): void {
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
            RecorderService.toggle();
        }

        function start(): void {
            RecorderService.start();
        }

        function stop(): void {
            RecorderService.stop();
        }
    }

    IpcHandler {
        target: "shell"

        function reload(): void {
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
    SettingsWindow {}
    FilesWindow {}
    MediaViewerWindow {}
    CapturePopover {}
    CaptureOverlay {}
    CaptureFeedbackOverlay {}
    VolumeOsd {}
    NotificationOverlay {}
    LockScreen {}
}
