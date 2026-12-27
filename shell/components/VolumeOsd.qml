import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../i18n"
import "../services"
import "ui"

Loader {
    id: osdLoader
    readonly property bool isOpen: AudioService.osdVisible
    property bool closing: false

    active: isOpen || closing
    sourceComponent: osdWindowComponent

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
        id: osdWindowComponent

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
                top: true
            }

            margins {
                top: Theme.popoverTopOffset
            }

            implicitWidth: 248
            implicitHeight: 54
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "kj-osd"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            SurfaceCard {
                id: osdCard
                anchors.fill: parent
                radius: Theme.radiusIsland

                property real animY: -6
                transformOrigin: Item.Top
                transform: Translate { y: osdCard.animY }
                scale: 0.96
                opacity: Theme.animBlurOpacityFloor

                ParallelAnimation {
                    id: enterAnim
                    NumberAnimation {
                        target: osdCard; property: "scale"
                        from: 0.96; to: 1.0; duration: Theme.animOsd
                        easing.type: Theme.animSpringEasing; easing.overshoot: Theme.animSpringOvershoot
                    }
                    NumberAnimation {
                        target: osdCard; property: "animY"
                        from: -6; to: 0; duration: Theme.animOsd
                        easing.type: Theme.animSpringEasing; easing.overshoot: Theme.animSpringOvershoot
                    }
                    NumberAnimation {
                        target: osdCard; property: "opacity"
                        from: Theme.animBlurOpacityFloor; to: 1.0; duration: Theme.animOsd
                        easing.type: Easing.OutCubic
                    }
                }

                ParallelAnimation {
                    id: exitAnim
                    onFinished: osdLoader.closing = false
                    NumberAnimation {
                        target: osdCard; property: "scale"
                        to: 0.96; duration: Theme.animPopoverOut; easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: osdCard; property: "animY"
                        to: -4; duration: Theme.animPopoverOut; easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: osdCard; property: "opacity"
                        to: 0.0; duration: Theme.animPopoverOut; easing.type: Easing.InCubic
                    }
                }

                Column {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.space4
                    anchors.rightMargin: Theme.space4
                    anchors.topMargin: Theme.space3
                    anchors.bottomMargin: Theme.space3
                    spacing: Theme.space2

                    Item {
                        width: parent.width
                        height: 18

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.space2

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: AudioService.muted ? "volume-x" : "volume-2"
                                size: 16
                                color: AudioService.muted ? Theme.textMuted : Theme.textPrimary
                            }

                            UiText {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "body"
                                text: AudioService.muted ? Strings.audioMuted : Strings.audioVolume
                                color: AudioService.muted ? Theme.textMuted : Theme.textPrimary
                            }
                        }

                        UiText {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            role: "body"
                            tabular: true
                            text: (AudioService.muted ? 0 : AudioService.volumePercent) + "%"
                            color: AudioService.muted ? Theme.textMuted : Theme.textPrimary
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: Theme.space1
                        radius: Theme.space1 / 2
                        color: Theme.surfaceTrack
                        clip: true

                        Rectangle {
                            height: parent.height
                            width: Math.round(parent.width * Math.max(0, Math.min(1, AudioService.volume)))
                            radius: parent.radius
                            color: AudioService.muted ? Theme.borderStrong : Theme.accent

                            Behavior on width {
                                NumberAnimation { duration: 70; easing.type: Easing.OutCubic }
                            }
                        }
                    }
                }
            }
        }
    }
}
