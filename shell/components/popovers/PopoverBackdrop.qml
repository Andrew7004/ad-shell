import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"

// Unified lazy click-outside dismissal backdrop shared across all island popovers & launcher
// (explicitly excludes SettingsWindow). Covers 100% of the screen including desktop gaps and
// empty spaces between the 3 TopBar islands while leaving only the 3 capsules interactive.
Loader {
    id: backdropLoader

    readonly property bool anyPopoverOpen: ControlCenterService.open
        || ControlCenterService.trayOverflowOpen
        || ControlCenterService.trayMenuOpen
        || ControlCenterService.appMenuOpen
        || CaptureService.captureOpen
        || LauncherService.open

    // Kept once created (a fullscreen surface is slow to map); with no popover open it has
    // no input region and draws nothing
    property bool warmed: false
    // A screen change can destroy the kept window: drop it while closed, so the next open builds a new one
    Connections {
        target: ControlCenterService
        function onScreensEpochChanged() {
            if (!(anyPopoverOpen)) {
                warmed = false;
            }
        }
    }
    active: anyPopoverOpen || warmed
    onLoaded: warmed = true
    sourceComponent: backdropWindowComponent

    Component {
        id: backdropWindowComponent

        PanelWindow {
            id: backdropWindow

            readonly property real bandY: Math.max(0, ControlCenterService.barBandY)
            readonly property real bandH: Math.max(0, ControlCenterService.barBandH)
            readonly property real lX: Math.max(0, ControlCenterService.leftIslandX)
            readonly property real lW: Math.max(0, ControlCenterService.leftIslandW)
            readonly property real cX: Math.max(0, ControlCenterService.centerIslandX)
            readonly property real cW: Math.max(0, ControlCenterService.centerIslandW)
            readonly property real rX: Math.max(0, ControlCenterService.rightIslandX)
            readonly property real rW: Math.max(0, ControlCenterService.rightIslandW)

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            margins {
                top: 0
                bottom: 0
                left: 0
                right: 0
            }

            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            // Inverse mask covering 100% of screen except the 3 TopBar island capsules
            mask: Region {
                regions: [
                    Region { item: topMarginStrip },
                    Region { item: leftEdgeStrip },
                    Region { item: gapLeftCenter },
                    Region { item: gapCenterRight },
                    Region { item: rightEdgeStrip },
                    Region { item: belowBarArea }
                ]
            }

            // Dedicated unblurred namespace on Top (above desktop/windows, below Overlay popovers)
            WlrLayershell.namespace: "kj-backdrop"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            // Imperceptible non-zero alpha guarantees Wayland/Umbriel pointer hit-testing on all pixels
            Rectangle {
                anchors.fill: parent
                visible: backdropLoader.anyPopoverOpen
                color: Qt.rgba(0, 0, 0, 0.004)
            }

            Item {
                id: topMarginStrip
                x: 0
                y: 0
                width: backdropWindow.width
                height: backdropLoader.anyPopoverOpen ? (backdropWindow.bandY) : 0
            }

            Item {
                id: leftEdgeStrip
                x: 0
                y: backdropWindow.bandY
                width: backdropWindow.lX
                height: backdropLoader.anyPopoverOpen ? (backdropWindow.bandH) : 0
            }

            Item {
                id: gapLeftCenter
                x: backdropWindow.lX + backdropWindow.lW
                y: backdropWindow.bandY
                width: Math.max(0, backdropWindow.cX - x)
                height: backdropLoader.anyPopoverOpen ? (backdropWindow.bandH) : 0
            }

            Item {
                id: gapCenterRight
                x: backdropWindow.cX + backdropWindow.cW
                y: backdropWindow.bandY
                width: Math.max(0, backdropWindow.rX - x)
                height: backdropLoader.anyPopoverOpen ? (backdropWindow.bandH) : 0
            }

            Item {
                id: rightEdgeStrip
                x: backdropWindow.rX + backdropWindow.rW
                y: backdropWindow.bandY
                width: Math.max(0, backdropWindow.width - x)
                height: backdropLoader.anyPopoverOpen ? (backdropWindow.bandH) : 0
            }

            Item {
                id: belowBarArea
                x: 0
                y: backdropWindow.bandY + backdropWindow.bandH
                width: backdropWindow.width
                height: backdropLoader.anyPopoverOpen ? (Math.max(0, backdropWindow.height - y)) : 0
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onPressed: ControlCenterService.closeAllPopovers()
            }
        }
    }
}
