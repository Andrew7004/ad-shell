import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../i18n"
import "../services"
import "ui"

WlSessionLock {
    id: sessionLock
    locked: LockService.locked

    WlSessionLockSurface {
        id: lockSurface

        readonly property real dpr: (Screen.devicePixelRatio && Screen.devicePixelRatio > 0)
            ? Screen.devicePixelRatio
            : 1.0

        SystemClock {
            id: lockClock
            precision: SystemClock.Minutes
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.canvasBg

            // Sharp native QHD wallpaper (zero global blur, unloaded when unlocked)
            Image {
                anchors.fill: parent
                source: sessionLock.locked ? Theme.wallpaper : ""
                sourceSize: (width > 0 && height > 0)
                    ? Qt.size(Math.round(width * lockSurface.dpr), Math.round(height * lockSurface.dpr))
                    : Qt.size(0, 0)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: true
                mipmap: false
            }

            // Top-center localized clock inside frosted 14px island
            Rectangle {
                anchors.top: parent.top
                anchors.topMargin: Theme.space6
                anchors.horizontalCenter: parent.horizontalCenter
                height: lockClockText.implicitHeight + Theme.space3 * 2
                implicitWidth: lockClockText.implicitWidth + Theme.space4 * 2
                radius: Theme.radiusIsland
                color: Theme.surfaceFrosted
                border.width: Theme.borderWidth
                border.color: Theme.borderFrosted

                UiText {
                    id: lockClockText
                    anchors.centerIn: parent
                    role: "display"
                    tabular: true
                    text: Strings.formatClock(lockClock.date)
                    color: Theme.textPrimary
                }
            }

            // Unified 380px matte unlock card (1:1 proportions with greeter)
            SurfaceCard {
                id: unlockCard
                width: Theme.authCardWidth
                height: cardColumn.implicitHeight + Theme.space6 * 2
                anchors.centerIn: parent

                Component.onCompleted: {
                    passwordField.focusInput();
                }

                Column {
                    id: cardColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theme.space6
                    spacing: Theme.space4

                    // Clean title (no decorative badges or compositor branding)
                    UiText {
                        width: parent.width
                        role: "title"
                        text: Strings.lockTitle
                        color: Theme.textPrimary
                    }

                    Rectangle {
                        width: parent.width
                        height: Theme.borderWidth
                        color: Theme.borderSubtle
                    }

                    Column {
                        width: parent.width
                        spacing: Theme.space1

                        UiText {
                            role: "body"
                            text: Strings.greeterPasswordLabel
                            color: Theme.textSecondary
                        }

                        TextField {
                            id: passwordField
                            width: parent.width
                            password: true
                            placeholder: Strings.lockPasswordPlaceholder
                            error: LockService.statusMessage.length > 0
                            enabled: !LockService.authenticating
                            onAccepted: {
                                const pwd = passwordField.text;
                                passwordField.text = "";
                                LockService.submitPassword(pwd);
                            }
                            onEscaped: {
                                passwordField.text = "";
                                LockService.cancelAuth();
                            }
                        }
                    }

                    // Semantic error line (danger)
                    Row {
                        visible: LockService.statusMessage.length > 0
                        width: parent.width
                        spacing: 6

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "alert-circle"
                            size: 14
                            color: Theme.danger
                        }

                        UiText {
                            width: parent.width - 20
                            role: "body"
                            text: LockService.statusMessage
                            color: Theme.danger
                            wrapMode: Text.WordWrap
                        }
                    }

                    // Actions: clean text-only primary CTA (1:1 with greeter) + Suspend
                    Column {
                        width: parent.width
                        spacing: Theme.space2

                        ActionButton {
                            width: parent.width
                            size: "large"
                            variant: "primary"
                            text: LockService.authenticating ? Strings.lockChecking : Strings.lockUnlock
                            enabled: !LockService.authenticating
                            onClicked: {
                                const pwd = passwordField.text;
                                passwordField.text = "";
                                LockService.submitPassword(pwd);
                            }
                        }

                        ActionButton {
                            width: parent.width
                            height: 36
                            iconName: "moon"
                            iconSize: 16
                            text: Strings.lockSuspend
                            onClicked: LockService.suspend()
                        }
                    }
                }
            }
        }
    }
}
