import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"

// Ephemeral click-through visual feedback for screenshots (Ceramic Shutter Pulse)
// and recording start (Coral REC Perimeter Pulse). Strictly lazy-loaded (0 RAM/CPU at rest).
Item {
    id: root

    property bool active: false
    property string cueKind: "" // "shutter" | "record"
    property bool hasCrop: false
    property real cropX: 0
    property real cropY: 0
    property real cropW: 0
    property real cropH: 0

    function triggerShutter(cropped, x, y, w, h) {
        if (!Theme.motionEnabled) {
            return;
        }
        cueKind = "shutter";
        hasCrop = Boolean(cropped);
        cropX = x || 0;
        cropY = y || 0;
        cropW = w || 0;
        cropH = h || 0;
        active = true;
        if (feedbackLoader.item && feedbackLoader.item.playCue) {
            feedbackLoader.item.playCue();
        }
    }

    function triggerRecordStart() {
        if (!Theme.motionEnabled) {
            return;
        }
        cueKind = "record";
        hasCrop = false;
        active = true;
        if (feedbackLoader.item && feedbackLoader.item.playCue) {
            feedbackLoader.item.playCue();
        }
    }

    Connections {
        target: CaptureService
        function onCaptureFlash(cropped, x, y, w, h) {
            root.triggerShutter(cropped, x, y, w, h);
        }
    }

    Connections {
        target: RecorderService
        function onRecordingStarted() {
            root.triggerRecordStart();
        }
    }

    Loader {
        id: feedbackLoader
        active: root.active
        sourceComponent: feedbackWindowComponent
    }

    Component {
        id: feedbackWindowComponent

        PanelWindow {
            id: cueWindow

            readonly property real dpr: (Screen.devicePixelRatio && Screen.devicePixelRatio > 0)
                ? Screen.devicePixelRatio
                : 1.0

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            // Strictly click-through (never intercepts pointer or keyboard)
            mask: Region {}

            WlrLayershell.namespace: "kj-capture-overlay"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            function playCue() {
                shutterAnim.stop();
                recordAnim.stop();
                shutterRect.opacity = 0.0;
                recordFrame.opacity = 0.0;
                if (root.cueKind === "record") {
                    recordAnim.restart();
                } else {
                    shutterAnim.restart();
                }
            }

            Component.onCompleted: playCue()

            // Ceramic Shutter Pulse (scoped to captured crop or full perimeter)
            Rectangle {
                id: shutterRect
                visible: root.cueKind === "shutter"
                x: root.hasCrop ? Math.round(root.cropX / cueWindow.dpr) : 0
                y: root.hasCrop ? Math.round(root.cropY / cueWindow.dpr) : 0
                width: root.hasCrop ? Math.round(root.cropW / cueWindow.dpr) : parent.width
                height: root.hasCrop ? Math.round(root.cropH / cueWindow.dpr) : parent.height
                radius: root.hasCrop ? 4 : 0
                color: Qt.rgba(Theme.gray50.r, Theme.gray50.g, Theme.gray50.b, root.hasCrop ? 0.24 : 0.16)
                border.width: root.hasCrop ? 2 : 3
                border.color: Theme.accent
                opacity: 0.0
            }

            // Bold Coral / Danger REC Perimeter Pulse on recording start
            Rectangle {
                id: recordFrame
                visible: root.cueKind === "record"
                anchors.fill: parent
                color: Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.14)
                border.width: 5
                border.color: Theme.danger
                opacity: 0.0
            }

            SequentialAnimation {
                id: shutterAnim
                onFinished: root.active = false

                NumberAnimation {
                    target: shutterRect
                    property: "opacity"
                    from: 0.0
                    to: 1.0
                    duration: Math.round(45 * Theme.motionScale)
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: shutterRect
                    property: "opacity"
                    from: 1.0
                    to: 0.0
                    duration: Math.round((root.hasCrop ? 200 : 230) * Theme.motionScale)
                    easing.type: Easing.OutCubic
                }
            }

            SequentialAnimation {
                id: recordAnim
                onFinished: root.active = false

                NumberAnimation {
                    target: recordFrame
                    property: "opacity"
                    from: 0.0
                    to: 1.0
                    duration: Math.round(180 * Theme.motionScale)
                    easing.type: Easing.OutCubic
                }
                PauseAnimation {
                    duration: Math.round(140 * Theme.motionScale)
                }
                NumberAnimation {
                    target: recordFrame
                    property: "opacity"
                    from: 1.0
                    to: 0.0
                    duration: Math.round(650 * Theme.motionScale)
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
