import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../i18n"
import "../services"
import "ui"

Loader {
    id: countdownLoader
    readonly property bool isOpen: CaptureService.countdownRemaining > 0
    property bool closing: false

    active: isOpen || closing
    sourceComponent: countdownWindowComponent

    onIsOpenChanged: {
        if (isOpen) {
            closing = false;
            if (item && item.playEnter) {
                item.playEnter();
            }
        } else if (item && item.playExit) {
            closing = true;
            item.playExit();
        }
    }

    Component {
        id: countdownWindowComponent

        PanelWindow {
            function playEnter() {
                exitAnim.stop();
                enterAnim.restart();
            }
            function playExit() {
                enterAnim.stop();
                exitAnim.restart();
            }

            Component.onCompleted: playEnter()
            anchors {
                bottom: true
            }

            margins {
                bottom: Theme.space6
            }

            implicitWidth: 200
            implicitHeight: 44
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "kj-osd"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            SurfaceCard {
                id: countdownCard
                anchors.fill: parent
                radius: Theme.radiusIsland

                transformOrigin: Item.Center
                scale: 0.94
                opacity: Theme.animBlurOpacityFloor

                ParallelAnimation {
                    id: enterAnim
                    NumberAnimation {
                        target: countdownCard; property: "scale"
                        from: 0.94; to: 1.0; duration: Theme.animOsd
                        easing.type: Theme.animSpringEasing; easing.overshoot: Theme.animSpringOvershoot
                    }
                    NumberAnimation {
                        target: countdownCard; property: "opacity"
                        from: Theme.animBlurOpacityFloor; to: 1.0; duration: Theme.animOsd
                        easing.type: Easing.OutCubic
                    }
                }

                ParallelAnimation {
                    id: exitAnim
                    onFinished: countdownLoader.closing = false
                    NumberAnimation {
                        target: countdownCard; property: "scale"
                        to: 0.96; duration: Theme.animPopoverOut; easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: countdownCard; property: "opacity"
                        to: 0.0; duration: Theme.animPopoverOut; easing.type: Easing.InCubic
                    }
                }

                Row {
                    anchors.centerIn: parent
                    spacing: Theme.space2

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "crop"
                        size: 16
                        color: Theme.textPrimary
                    }

                    UiText {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "body"
                        tabular: true
                        text: Strings.captureCountdownPrefix + " " + CaptureService.countdownRemaining + " s"
                        color: Theme.textPrimary
                    }
                }
            }
        }
    }
}
