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
            id: surfaceRoot
            anchors.fill: parent
            color: Theme.canvasBg

            // Sharp native wallpaper painted synchronously on frame 0 (zero black/transparent flash)
            Image {
                anchors.fill: parent
                source: sessionLock.locked ? Theme.wallpaper : ""
                sourceSize: (width > 0 && height > 0)
                    ? Qt.size(Math.round(width * lockSurface.dpr), Math.round(height * lockSurface.dpr))
                    : Qt.size(0, 0)
                fillMode: Image.PreserveAspectCrop
                asynchronous: false
                cache: false
                smooth: true
                mipmap: false
            }

            // Crisp staggered enter animation on lock (pure opacity + Translate y; zero scale text wobble)
            ParallelAnimation {
                id: lockEnterAnim
                NumberAnimation {
                    target: lockClockCard; property: "opacity"
                    from: 0.0; to: 1.0
                    duration: Theme.motionLevel === "reduced" ? 110 : 210
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: lockClockCard; property: "animY"
                    from: 16; to: 0
                    duration: Theme.motionLevel === "reduced" ? 110 : 220
                    easing.type: Easing.OutCubic
                }
                SequentialAnimation {
                    PauseAnimation { duration: Theme.motionLevel === "spring" ? 45 : 0 }
                    ParallelAnimation {
                        NumberAnimation {
                            target: unlockCard; property: "opacity"
                            from: 0.0; to: 1.0
                            duration: Theme.motionLevel === "reduced" ? 110 : 210
                            easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: unlockCard; property: "animY"
                            from: 18; to: 0
                            duration: Theme.motionLevel === "reduced" ? 110 : 220
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            // Smooth unlock exit animation (keeps surface opaque so Wayland never flashes black)
            ParallelAnimation {
                id: lockExitAnim
                NumberAnimation {
                    target: lockStack; property: "opacity"
                    to: 0.0
                    duration: Theme.motionLevel === "reduced" ? 90 : 155
                    easing.type: Easing.InCubic
                }
                NumberAnimation {
                    target: lockStack; property: "exitY"
                    to: -12
                    duration: Theme.motionLevel === "reduced" ? 90 : 155
                    easing.type: Easing.InCubic
                }
            }

            // Tactile horizontal micro-shake on wrong password
            SequentialAnimation {
                id: lockShakeAnim
                NumberAnimation { target: unlockCard; property: "shakeX"; to: -7; duration: 35; easing.type: Easing.OutCubic }
                NumberAnimation { target: unlockCard; property: "shakeX"; to: 7; duration: 40; easing.type: Easing.InOutCubic }
                NumberAnimation { target: unlockCard; property: "shakeX"; to: -4; duration: 35; easing.type: Easing.InOutCubic }
                NumberAnimation { target: unlockCard; property: "shakeX"; to: 4; duration: 35; easing.type: Easing.InOutCubic }
                NumberAnimation { target: unlockCard; property: "shakeX"; to: 0; duration: 35; easing.type: Easing.OutCubic }
            }

            Connections {
                target: LockService
                function onUnlockingChanged() {
                    if (LockService.unlocking && Theme.motionEnabled) {
                        lockEnterAnim.stop();
                        lockExitAnim.restart();
                    }
                }
                function onAuthFailed() {
                    if (Theme.motionEnabled) {
                        lockShakeAnim.restart();
                    }
                }
            }

            Component.onCompleted: {
                if (Theme.motionEnabled) {
                    Qt.callLater(function() {
                        lockEnterAnim.restart();
                    });
                } else {
                    lockClockCard.opacity = 1.0;
                    lockClockCard.animY = 0;
                    unlockCard.opacity = 1.0;
                    unlockCard.animY = 0;
                }
            }

            // Centered vertical stack: crisp architectural clock + Ceramic Coral Bento unlock card (1:1 with greeter)
            Column {
                id: lockStack
                anchors.centerIn: parent
                spacing: Theme.space4

                property real exitY: 0
                transform: Translate { y: lockStack.exitY }

                // Minimal Ceramic clock pill (tabular HH:MM + Coral dot + localized date)
                Rectangle {
                    id: lockClockCard
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Theme.authCardWidth
                    height: clockCol.implicitHeight + 22
                    radius: Theme.radiusPanel
                    color: Theme.railBg
                    border.width: Theme.borderWidth
                    border.color: Theme.borderFrosted

                    property real animY: Theme.motionEnabled ? 16 : 0
                    opacity: Theme.motionEnabled ? 0.0 : 1.0
                    transform: Translate { y: lockClockCard.animY }

                    Column {
                        id: clockCol
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Strings.formatTime(lockClock.date, true)
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: 48
                            font.weight: Font.Light
                            font.letterSpacing: -1.5
                            font.features: ({ "tnum": 1 })
                            renderType: Theme.fontRenderType
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 7

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 5
                                height: 5
                                radius: 2.5
                                color: Theme.accent
                            }

                            UiText {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "caption"
                                font.weight: Font.Medium
                                text: Strings.formatShortDate(lockClock.date).toUpperCase()
                                color: Theme.textSecondary
                            }
                        }
                    }
                }

                // Ceramic Coral Bento unlock shell (1:1 with greeter.qml)
                Rectangle {
                    id: unlockCard
                    width: Theme.authCardWidth
                    height: innerUnlockCard.implicitHeight + (Theme.bentoPadding * 2)
                    radius: Theme.radiusPanel
                    color: Theme.railBg
                    border.width: Theme.borderWidth
                    border.color: Theme.borderFrosted

                    property real animY: Theme.motionEnabled ? 18 : 0
                    property real shakeX: 0
                    opacity: Theme.motionEnabled ? 0.0 : 1.0
                    transform: Translate { x: unlockCard.shakeX; y: unlockCard.animY }

                    Component.onCompleted: {
                        passwordField.focusInput();
                    }

                    BentoCard {
                        id: innerUnlockCard
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Theme.bentoPadding
                        pad: Theme.space4
                        spacing: Theme.space3

                        // Card header: kj-logo + lock title
                        Row {
                            width: parent.width
                            spacing: Theme.space2

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "kj-logo"
                                size: 16
                                color: Theme.accent
                            }

                            UiText {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "title"
                                font.weight: Font.DemiBold
                                text: Strings.lockTitle
                                color: Theme.textPrimary
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: Theme.borderWidth
                            color: Theme.borderHairline
                        }

                        Column {
                            width: parent.width
                            spacing: Theme.space1

                            UiText {
                                role: "caption"
                                font.weight: Font.Medium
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

                        // Semantic inline error banner (danger)
                        Rectangle {
                            visible: LockService.statusMessage.length > 0
                            width: parent.width
                            implicitHeight: lockErrRow.implicitHeight + 12
                            radius: Theme.radiusControl
                            color: Theme.dangerSubtle
                            border.width: Theme.borderWidth
                            border.color: Theme.dangerBorder

                            Row {
                                id: lockErrRow
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: 8
                                spacing: 6

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "alert-circle"
                                    size: 14
                                    color: Theme.danger
                                }

                                UiText {
                                    width: parent.width - 20
                                    role: "caption"
                                    text: LockService.statusMessage
                                    color: Theme.danger
                                    font.weight: Font.Medium
                                    wrapMode: Text.WordWrap
                                }
                            }
                        }

                        // Actions: primary Coral CTA + secondary Suspend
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
                                variant: "secondary"
                                iconName: "moon"
                                iconSize: 15
                                text: Strings.lockSuspend
                                onClicked: LockService.suspend()
                            }
                        }
                    }
                }

                // Compact Ceramic Coral Bento Now Playing card (visible ONLY when MPRIS player is active)
                Rectangle {
                    id: lockMediaCard
                    visible: MprisService.hasPlayer && MprisService.displayTitle.length > 0
                    width: Theme.authCardWidth
                    height: lockMediaBento.implicitHeight + (Theme.bentoPadding * 2)
                    radius: Theme.radiusPanel
                    color: Theme.railBg
                    border.width: Theme.borderWidth
                    border.color: Theme.borderFrosted
                    opacity: unlockCard.opacity
                    transform: Translate { y: unlockCard.animY }

                    BentoCard {
                        id: lockMediaBento
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Theme.bentoPadding
                        pad: 10
                        spacing: 8

                        Row {
                            width: parent.width
                            spacing: 10

                            // 40x40 rounded album art with Ceramic disc fallback
                            Rectangle {
                                id: lockArtBox
                                anchors.verticalCenter: parent.verticalCenter
                                width: 40
                                height: 40
                                radius: 8
                                color: Theme.surfaceSecondary
                                border.width: Theme.borderWidth
                                border.color: Theme.borderHairline
                                clip: true
                                scale: MprisService.isPlaying ? 1.0 : 0.94
                                opacity: MprisService.isPlaying ? 1.0 : 0.84

                                Behavior on scale {
                                    enabled: Theme.motionEnabled
                                    NumberAnimation { duration: Theme.animTabSwitch; easing.type: Easing.OutCubic }
                                }

                                Icon {
                                    visible: lockArtImg.status !== Image.Ready
                                    anchors.centerIn: parent
                                    name: "disc"
                                    size: 18
                                    color: Theme.accent
                                }

                                Image {
                                    id: lockArtImg
                                    anchors.fill: parent
                                    source: MprisService.artUrl
                                    sourceSize: Qt.size(96, 96)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                    smooth: true
                                }
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - lockArtBox.width - lockMediaBtns.width - 20
                                spacing: 1

                                UiText {
                                    width: parent.width
                                    role: "body"
                                    font.weight: Font.DemiBold
                                    text: MprisService.displayTitle
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                UiText {
                                    visible: MprisService.displaySubtitle.length > 0
                                    width: parent.width
                                    role: "micro"
                                    text: MprisService.displaySubtitle
                                    color: Theme.textSecondary
                                    elide: Text.ElideRight
                                }
                            }

                            Row {
                                id: lockMediaBtns
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3

                                // Previous
                                Rectangle {
                                    width: 26
                                    height: 26
                                    anchors.verticalCenter: parent.verticalCenter
                                    radius: Theme.bentoRowRadius
                                    color: "transparent"
                                    opacity: MprisService.canGoPrevious ? 1.0 : 0.35

                                    StateOverlay {
                                        hovered: lockPrevMouse.containsMouse && lockPrevMouse.enabled
                                        pressed: lockPrevMouse.pressed && lockPrevMouse.enabled
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        name: "skip-back"
                                        size: 13
                                        color: lockPrevMouse.containsMouse ? Theme.accent : Theme.textPrimary
                                    }

                                    MouseArea {
                                        id: lockPrevMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: MprisService.canGoPrevious
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: MprisService.previous()
                                    }
                                }

                                // Coral Play / Pause
                                Rectangle {
                                    width: 30
                                    height: 28
                                    anchors.verticalCenter: parent.verticalCenter
                                    radius: 8
                                    color: Theme.accentSubtle
                                    border.width: Theme.borderWidth
                                    border.color: Theme.accentBorder
                                    opacity: MprisService.canPlayPause ? 1.0 : 0.4

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: Theme.accent
                                        opacity: (MprisService.canPlayPause && lockPlayMouse.containsMouse) ? 1.0 : 0.0
                                        Behavior on opacity {
                                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    transformOrigin: Item.Center
                                    scale: (MprisService.canPlayPause && lockPlayMouse.pressed) ? 0.92 : 1.0
                                    Behavior on scale {
                                        NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        name: MprisService.isPlaying ? "pause" : "play"
                                        size: 14
                                        color: (MprisService.canPlayPause && lockPlayMouse.containsMouse) ? Theme.textOnAccent : Theme.accent
                                    }

                                    MouseArea {
                                        id: lockPlayMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: MprisService.canPlayPause
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: MprisService.togglePlay()
                                    }
                                }

                                // Next
                                Rectangle {
                                    width: 26
                                    height: 26
                                    anchors.verticalCenter: parent.verticalCenter
                                    radius: Theme.bentoRowRadius
                                    color: "transparent"
                                    opacity: MprisService.canGoNext ? 1.0 : 0.35

                                    StateOverlay {
                                        hovered: lockNextMouse.containsMouse && lockNextMouse.enabled
                                        pressed: lockNextMouse.pressed && lockNextMouse.enabled
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        name: "skip-forward"
                                        size: 13
                                        color: lockNextMouse.containsMouse ? Theme.accent : Theme.textPrimary
                                    }

                                    MouseArea {
                                        id: lockNextMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: MprisService.canGoNext
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: MprisService.next()
                                    }
                                }
                            }
                        }

                        // Thin Coral progress bar
                        Rectangle {
                            visible: MprisService.lengthSec > 0
                            width: parent.width
                            height: 3
                            radius: 1.5
                            color: Theme.surfaceTrack

                            Rectangle {
                                width: Math.round(parent.width * MprisService.progressRatio)
                                height: parent.height
                                radius: parent.radius
                                color: Theme.accent
                            }
                        }
                    }
                }
            }
        }
    }
}
