import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../i18n"
import "../../services"
import "../ui"

// Lazy centered Ceramic Coral MPRIS media popover (Concept A Bento, 0 RAM/CPU when closed).
Loader {
    id: mediaPopoverLoader

    readonly property bool isOpen: ControlCenterService.activePopover === "media" && MprisService.hasPlayer
    property bool closing: false

    // Keep the window once it has been opened: mapping a fresh layer surface on every open
    // stalls the first frames by ~120 ms. While closed it stays mapped but empty, with no
    // input region and no keyboard focus.
    property bool warmed: false
    // A screen change can destroy the kept window: drop it while closed, so the next open builds a new one
    Connections {
        target: ControlCenterService
        function onScreensEpochChanged() {
            if (!(isOpen || closing)) {
                warmed = false;
            }
        }
    }
    active: isOpen || closing || warmed
    onLoaded: {
        warmed = true;
        _syncShown();
    }
    onClosingChanged: _syncShown()
    // Keyboard focus is taken once the enter animation has run: the focus switch makes the
    // compositor hold the next frame (~60 ms), which showed as a hitch mid-animation
    property bool focusReady: false
    Timer {
        id: focusDelay
        interval: Theme.animPopoverIn + 40
        onTriggered: mediaPopoverLoader.focusReady = mediaPopoverLoader.isOpen
    }
    function _syncShown() {
        if (!item || !item.contentItem) {
            return;
        }
        const shown = isOpen || closing;
        item.contentItem.visible = shown;
        if (isOpen) {
            if (!focusReady) {
                focusDelay.restart();
            }
        } else {
            focusDelay.stop();
            focusReady = false;
        }
        if (!shown && item.clearOnHide) {
            item.clearOnHide();
        }
    }
    sourceComponent: mediaPopoverComponent

    onIsOpenChanged: {
        if (isOpen) {
            _syncShown();
        }
        if (isOpen) {
            closing = false;
            MprisService.syncPositionNow();
            if (item && item.playEnter) {
                item.playEnter();
            }
        } else if (ControlCenterService.activePopover.length > 0) {
            closing = false;
        } else if (item && item.playExit) {
            closing = true;
            item.playExit();
        }
        _syncShown();
    }

    Component {
        id: mediaPopoverComponent

        PanelWindow {
            id: popWin
            screen: ControlCenterService.popoverScreen

            // No input while closed: the window stays mapped (see warmed)
            mask: Region {
                item: (mediaPopoverLoader.isOpen || mediaPopoverLoader.closing) ? popWin.contentItem : null
            }

            property bool draggingSeek: false
            property real draftRatio: 0

            function playEnter() {
                exitAnim.stop();
                bentoCard.opacity = Theme.motionEnabled ? 0.0 : 1.0;
                popoverCard.contentAnimY = Theme.motionEnabled ? -4 : 0;
                enterGate.arm();
                keyHandler.forceActiveFocus();
            }

            EnterGate {
                id: enterGate
                onReady: enterAnim.restart()
            }

            function playExit() {
                enterGate.stop();
                enterAnim.stop();
                exitAnim.restart();
            }

            Component.onCompleted: playEnter()

            // Centered under the bar button that opened it (screen center when opened another way)
            readonly property real _screenW: screen ? screen.width : 1920
            anchors {
                top: true
                left: true
            }

            margins {
                top: Theme.popoverTopOffset - 8
                left: ControlCenterService.popoverLeft(_screenW, implicitWidth, Math.round((_screenW - implicitWidth) / 2))
            }

            implicitWidth: 320
            implicitHeight: Math.max(120, bentoCard.implicitHeight + (Theme.bentoPadding * 2)) + 8
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "kj-popover"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: mediaPopoverLoader.focusReady
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None

            Item {
                id: keyHandler
                focus: true
                Keys.onEscapePressed: ControlCenterService.hide()
                Keys.onSpacePressed: MprisService.togglePlay()
                Keys.onLeftPressed: MprisService.seekRelative(-10)
                Keys.onRightPressed: MprisService.seekRelative(10)
            }

            SurfaceCard {
                id: popoverCard
                bento: true
                x: 0
                y: 8
                width: parent.width
                height: parent.height - 8

                property real animY: Theme.motionEnabled ? -8 : 0
                property real contentAnimY: Theme.motionEnabled ? -4 : 0
                transform: Translate { y: popoverCard.animY }
                opacity: Theme.motionEnabled ? Theme.animBlurOpacityFloor : 1.0

                // Uniform Two-Phase Peel animation shared across all island popovers
                ParallelAnimation {
                    id: enterAnim
                    NumberAnimation {
                        target: popoverCard; property: "animY"
                        from: Theme.motionEnabled ? -8 : 0; to: 0
                        duration: Theme.animPopoverIn
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: popoverCard; property: "opacity"
                        from: Theme.motionEnabled ? Theme.animBlurOpacityFloor : 1.0; to: 1.0
                        duration: Theme.animOpacityIn
                        easing.type: Easing.OutCubic
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: Theme.motionLevel === "spring" ? 25 : 0 }
                        ParallelAnimation {
                            NumberAnimation {
                                target: bentoCard; property: "opacity"
                                from: Theme.motionEnabled ? 0.0 : 1.0; to: 1.0
                                duration: Theme.motionEnabled ? Math.round(130 * Theme.motionScale) : 0
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                target: popoverCard; property: "contentAnimY"
                                from: Theme.motionEnabled ? -4 : 0; to: 0
                                duration: Theme.motionEnabled ? Math.round(140 * Theme.motionScale) : 0
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                ParallelAnimation {
                    id: exitAnim
                    onFinished: mediaPopoverLoader.closing = false
                    NumberAnimation {
                        target: bentoCard; property: "opacity"
                        to: 0.0; duration: Theme.motionEnabled ? Math.round(65 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: popoverCard; property: "contentAnimY"
                        to: -4; duration: Theme.motionEnabled ? Math.round(65 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: popoverCard; property: "animY"
                        to: -6; duration: Theme.motionEnabled ? Math.round(105 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: popoverCard; property: "opacity"
                        to: 0.0; duration: Theme.motionEnabled ? Math.round(105 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                }

                BentoCard {
                    id: bentoCard
                    opacity: Theme.motionEnabled ? 0.0 : 1.0
                    transform: Translate { y: popoverCard.contentAnimY }
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theme.bentoPadding
                    pad: 11
                    spacing: 10

                    // Track artwork + metadata + player switcher
                    Row {
                        width: parent.width
                        spacing: 11

                        // 54x54 rounded album art with graceful Ceramic fallback
                        Rectangle {
                            id: artBox
                            anchors.verticalCenter: parent.verticalCenter
                            width: 54
                            height: 54
                            radius: Theme.bentoCardRadius
                            color: Theme.surfaceSecondary
                            border.width: Theme.borderWidth
                            border.color: Theme.borderHairline
                            clip: true
                            transformOrigin: Item.Center
                            scale: MprisService.isPlaying ? 1.0 : 0.95
                            opacity: MprisService.isPlaying ? 1.0 : 0.85

                            Behavior on scale {
                                enabled: Theme.motionEnabled
                                NumberAnimation { duration: Theme.animTabSwitch; easing.type: Easing.OutCubic }
                            }
                            Behavior on opacity {
                                enabled: Theme.motionEnabled
                                NumberAnimation { duration: Theme.animTabSwitch; easing.type: Easing.OutCubic }
                            }

                            Icon {
                                visible: artImg.status !== Image.Ready
                                anchors.centerIn: parent
                                name: "disc"
                                size: 22
                                color: Theme.accent
                            }

                            Image {
                                id: artImg
                                anchors.fill: parent
                                source: MprisService.artUrl
                                sourceSize: Qt.size(128, 128)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: false
                                smooth: true
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - artBox.width - 11
                            spacing: 2

                            // App name + optional multi-player cycle pill
                            Item {
                                width: parent.width
                                height: 18

                                UiText {
                                    anchors.left: parent.left
                                    anchors.right: playerSwitchBtn.visible ? playerSwitchBtn.left : parent.right
                                    anchors.rightMargin: playerSwitchBtn.visible ? 6 : 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "micro"
                                    font.weight: Font.DemiBold
                                    text: (MprisService.playerName || Strings.mediaPlayerFallbackApp).toUpperCase()
                                    color: Theme.accent
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    id: playerSwitchBtn
                                    visible: MprisService.playerCount > 1
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 18
                                    implicitWidth: switchRow.implicitWidth + 10
                                    radius: 5
                                    color: Theme.surfaceSecondary
                                    border.width: Theme.borderWidth
                                    border.color: swMouse.containsMouse ? Theme.accentBorder : Theme.borderHairline

                                    StateOverlay {
                                        hovered: swMouse.containsMouse
                                        pressed: swMouse.pressed
                                    }

                                    Row {
                                        id: switchRow
                                        anchors.centerIn: parent
                                        spacing: 3

                                        UiText {
                                            role: "micro"
                                            tabular: true
                                            font.weight: Font.DemiBold
                                            text: (MprisService.activeIndex + 1) + "/" + MprisService.playerCount
                                            color: swMouse.containsMouse ? Theme.accent : Theme.textSecondary
                                        }
                                    }

                                    MouseArea {
                                        id: swMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: MprisService.cyclePlayer()
                                    }
                                }
                            }

                            // Seamless scrolling marquee for long titles (only scrolls when wider than slot & playing)
                            Item {
                                id: popTitleViewport
                                width: parent.width
                                height: popTitleLead.implicitHeight
                                clip: true
                                readonly property int gapPx: 28
                                readonly property real textW: Math.ceil(popTitleLead.implicitWidth)
                                readonly property bool shouldScroll: mediaPopoverLoader.isOpen
                                    && MprisService.isPlaying
                                    && Theme.motionEnabled
                                    && textW > width

                                Row {
                                    id: popTitleTrack
                                    spacing: popTitleViewport.gapPx
                                    property real scrollX: 0
                                    transform: Translate { x: popTitleTrack.scrollX }

                                    Connections {
                                        target: MprisService
                                        function onDisplayTitleChanged() {
                                            popTitleTrack.scrollX = 0;
                                            if (popTitleViewport.shouldScroll) {
                                                popTitleAnim.restart();
                                            }
                                        }
                                    }

                                    SequentialAnimation {
                                        id: popTitleAnim
                                        running: popTitleViewport.shouldScroll
                                        loops: Animation.Infinite
                                        onRunningChanged: {
                                            if (!running) {
                                                popTitleTrack.scrollX = 0;
                                            }
                                        }
                                        PauseAnimation { duration: 1800 }
                                        NumberAnimation {
                                            target: popTitleTrack
                                            property: "scrollX"
                                            from: 0
                                            to: -(popTitleViewport.textW + popTitleViewport.gapPx)
                                            duration: Math.max(3000, Math.round((popTitleViewport.textW + popTitleViewport.gapPx) * 38))
                                            easing.type: Easing.Linear
                                        }
                                    }

                                    UiText {
                                        id: popTitleLead
                                        role: "title"
                                        font.weight: Font.DemiBold
                                        renderType: popTitleViewport.shouldScroll ? Text.QtRendering : Theme.fontRenderType
                                        text: MprisService.displayTitle || Strings.mediaPlayerNoTrack
                                        color: Theme.textPrimary
                                    }

                                    UiText {
                                        visible: popTitleViewport.shouldScroll
                                        role: "title"
                                        font.weight: Font.DemiBold
                                        renderType: Text.QtRendering
                                        text: MprisService.displayTitle || Strings.mediaPlayerNoTrack
                                        color: Theme.textPrimary
                                    }
                                }

                                // Subtle edge fades matching BentoCard surface
                                Rectangle {
                                    visible: popTitleTrack.scrollX < -1
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: 6
                                    z: 2
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: Theme.surfaceCard }
                                        GradientStop { position: 1.0; color: "transparent" }
                                    }
                                }

                                Rectangle {
                                    visible: popTitleViewport.textW > popTitleViewport.width
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: 8
                                    z: 2
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 1.0; color: Theme.surfaceCard }
                                    }
                                }
                            }

                            UiText {
                                visible: MprisService.displaySubtitle.length > 0
                                width: parent.width
                                role: "caption"
                                text: MprisService.displaySubtitle
                                color: Theme.textSecondary
                                elide: Text.ElideRight
                            }
                        }
                    }

                    // Interactive Coral scrubbing progress bar + tabular timestamps
                    Column {
                        visible: MprisService.lengthSec > 0
                        width: parent.width
                        spacing: 3

                        Item {
                            id: seekTrack
                            width: parent.width
                            height: 16

                            readonly property real displayRatio: popWin.draggingSeek
                                ? popWin.draftRatio
                                : MprisService.progressRatio

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                height: 4
                                radius: 2
                                color: Theme.surfaceTrack

                                Rectangle {
                                    width: Math.round(parent.width * seekTrack.displayRatio)
                                    height: parent.height
                                    radius: 2
                                    color: Theme.accent

                                    Behavior on width {
                                        enabled: !popWin.draggingSeek && Theme.motionEnabled
                                        NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                                    }
                                }
                            }

                            Item {
                                width: 10
                                height: 10
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.max(0, Math.min(parent.width - width, Math.round(parent.width * seekTrack.displayRatio) - 5))

                                Behavior on x {
                                    enabled: !popWin.draggingSeek && Theme.motionEnabled
                                    NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 5
                                    color: Theme.accent
                                    transformOrigin: Item.Center
                                    scale: Theme.motionEnabled && MprisService.canSeek
                                        ? (seekMouse.pressed ? 1.32 : (seekMouse.containsMouse ? 1.18 : 1.0))
                                        : 1.0

                                    Behavior on scale {
                                        NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                                    }
                                }
                            }

                            MouseArea {
                                id: seekMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                preventStealing: true
                                enabled: MprisService.canSeek && MprisService.lengthSec > 0
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

                                function ratioFromX(mx) {
                                    return Math.max(0, Math.min(1, mx / Math.max(1, width)));
                                }
                                onPressed: function(mouse) {
                                    popWin.draggingSeek = true;
                                    popWin.draftRatio = ratioFromX(mouse.x);
                                }
                                onPositionChanged: function(mouse) {
                                    if (pressed) {
                                        popWin.draftRatio = ratioFromX(mouse.x);
                                    }
                                }
                                onReleased: {
                                    popWin.draggingSeek = false;
                                    MprisService.seekTo(popWin.draftRatio * MprisService.lengthSec);
                                }
                                onCanceled: popWin.draggingSeek = false
                            }
                        }

                        Item {
                            width: parent.width
                            height: 14

                            UiText {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                role: "micro"
                                tabular: true
                                text: MprisService.formatTime(
                                    popWin.draggingSeek
                                        ? (popWin.draftRatio * MprisService.lengthSec)
                                        : MprisService.positionSec
                                )
                                color: Theme.textMuted
                            }

                            UiText {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                role: "micro"
                                tabular: true
                                text: MprisService.formatTime(MprisService.lengthSec)
                                color: Theme.textMuted
                            }
                        }
                    }

                    // Animated transport controls: -10s | Prev | Play/Pause | Next | +10s
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 6

                        // Rewind -10s (counter-clockwise spin micro-animation)
                        Rectangle {
                            width: 42
                            height: 30
                            radius: Theme.radiusControl
                            color: "transparent"
                            opacity: MprisService.canSeek ? 1.0 : 0.35

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                color: Theme.accentSubtle
                                border.width: Theme.borderWidth
                                border.color: Theme.accentBorder
                                opacity: (MprisService.canSeek && rewMouse.containsMouse) ? 1.0 : 0.0
                                Behavior on opacity {
                                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                }
                            }

                            transformOrigin: Item.Center
                            scale: (MprisService.canSeek && rewMouse.pressed) ? Theme.pressScaleButton : 1.0
                            Behavior on scale {
                                NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                            }

                            Row {
                                anchors.centerIn: parent
                                spacing: 2

                                Icon {
                                    id: rewIcon
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "rotate-ccw"
                                    size: 13
                                    color: (MprisService.canSeek && rewMouse.containsMouse) ? Theme.accent : Theme.textPrimary

                                    SequentialAnimation {
                                        id: rewSpinAnim
                                        NumberAnimation { target: rewIcon; property: "rotation"; to: -32; duration: Theme.motionEnabled ? Math.round(110 * Theme.motionScale) : 0; easing.type: Easing.OutCubic }
                                        NumberAnimation { target: rewIcon; property: "rotation"; to: 0; duration: Theme.motionEnabled ? Math.round(150 * Theme.motionScale) : 0; easing.type: Easing.OutCubic }
                                    }
                                }

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "micro"
                                    tabular: true
                                    font.weight: Font.DemiBold
                                    text: "10"
                                    color: (MprisService.canSeek && rewMouse.containsMouse) ? Theme.accent : Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: rewMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: MprisService.canSeek
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    if (Theme.motionEnabled) rewSpinAnim.restart();
                                    MprisService.seekRelative(-10);
                                }
                            }
                        }

                        // Previous track (left nudge micro-animation)
                        Rectangle {
                            width: 32
                            height: 30
                            radius: Theme.radiusControl
                            color: "transparent"
                            opacity: MprisService.canGoPrevious ? 1.0 : 0.35

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                color: Theme.accentSubtle
                                border.width: Theme.borderWidth
                                border.color: Theme.accentBorder
                                opacity: (MprisService.canGoPrevious && prevMouse.containsMouse) ? 1.0 : 0.0
                                Behavior on opacity {
                                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                }
                            }

                            transformOrigin: Item.Center
                            scale: (MprisService.canGoPrevious && prevMouse.pressed) ? Theme.pressScaleButton : 1.0
                            Behavior on scale {
                                NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                            }

                            Icon {
                                id: prevIcon
                                anchors.centerIn: parent
                                name: "skip-back"
                                size: 15
                                color: (MprisService.canGoPrevious && prevMouse.containsMouse) ? Theme.accent : Theme.textPrimary

                                property real nudgeX: 0
                                transform: Translate { x: prevIcon.nudgeX }

                                SequentialAnimation {
                                    id: prevNudgeAnim
                                    NumberAnimation { target: prevIcon; property: "nudgeX"; to: -3.5; duration: Theme.motionEnabled ? Math.round(95 * Theme.motionScale) : 0; easing.type: Easing.OutCubic }
                                    NumberAnimation { target: prevIcon; property: "nudgeX"; to: 0; duration: Theme.motionEnabled ? Math.round(140 * Theme.motionScale) : 0; easing.type: Easing.OutCubic }
                                }
                            }

                            MouseArea {
                                id: prevMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: MprisService.canGoPrevious
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    if (Theme.motionEnabled) prevNudgeAnim.restart();
                                    MprisService.previous();
                                }
                            }
                        }

                        // Primary Coral Play / Pause button (tactile pop animation)
                        Rectangle {
                            width: 44
                            height: 34
                            anchors.verticalCenter: parent.verticalCenter
                            radius: 10
                            color: Theme.accentSubtle
                            border.width: Theme.borderWidth
                            border.color: Theme.accentBorder
                            opacity: MprisService.canPlayPause ? 1.0 : 0.4

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                color: Theme.accent
                                opacity: (MprisService.canPlayPause && playMouse.containsMouse) ? 1.0 : 0.0
                                Behavior on opacity {
                                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                }
                            }

                            transformOrigin: Item.Center
                            scale: (MprisService.canPlayPause && playMouse.pressed) ? 0.92 : 1.0
                            Behavior on scale {
                                NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                            }

                            Icon {
                                id: playIcon
                                anchors.centerIn: parent
                                name: MprisService.isPlaying ? "pause" : "play"
                                size: 16
                                color: (MprisService.canPlayPause && playMouse.containsMouse) ? Theme.textOnAccent : Theme.accent
                                transformOrigin: Item.Center

                                SequentialAnimation {
                                    id: playPopAnim
                                    NumberAnimation { target: playIcon; property: "scale"; from: 0.74; to: 1.12; duration: Theme.motionEnabled ? Math.round(115 * Theme.motionScale) : 0; easing.type: Easing.OutCubic }
                                    NumberAnimation { target: playIcon; property: "scale"; to: 1.0; duration: Theme.motionEnabled ? Math.round(110 * Theme.motionScale) : 0; easing.type: Easing.OutCubic }
                                }
                            }

                            MouseArea {
                                id: playMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: MprisService.canPlayPause
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    if (Theme.motionEnabled) playPopAnim.restart();
                                    MprisService.togglePlay();
                                }
                            }
                        }

                        // Next track (right nudge micro-animation)
                        Rectangle {
                            width: 32
                            height: 30
                            radius: Theme.radiusControl
                            color: "transparent"
                            opacity: MprisService.canGoNext ? 1.0 : 0.35

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                color: Theme.accentSubtle
                                border.width: Theme.borderWidth
                                border.color: Theme.accentBorder
                                opacity: (MprisService.canGoNext && nextMouse.containsMouse) ? 1.0 : 0.0
                                Behavior on opacity {
                                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                }
                            }

                            transformOrigin: Item.Center
                            scale: (MprisService.canGoNext && nextMouse.pressed) ? Theme.pressScaleButton : 1.0
                            Behavior on scale {
                                NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                            }

                            Icon {
                                id: nextIcon
                                anchors.centerIn: parent
                                name: "skip-forward"
                                size: 15
                                color: (MprisService.canGoNext && nextMouse.containsMouse) ? Theme.accent : Theme.textPrimary

                                property real nudgeX: 0
                                transform: Translate { x: nextIcon.nudgeX }

                                SequentialAnimation {
                                    id: nextNudgeAnim
                                    NumberAnimation { target: nextIcon; property: "nudgeX"; to: 3.5; duration: Theme.motionEnabled ? Math.round(95 * Theme.motionScale) : 0; easing.type: Easing.OutCubic }
                                    NumberAnimation { target: nextIcon; property: "nudgeX"; to: 0; duration: Theme.motionEnabled ? Math.round(140 * Theme.motionScale) : 0; easing.type: Easing.OutCubic }
                                }
                            }

                            MouseArea {
                                id: nextMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: MprisService.canGoNext
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    if (Theme.motionEnabled) nextNudgeAnim.restart();
                                    MprisService.next();
                                }
                            }
                        }

                        // Forward +10s (clockwise spin micro-animation)
                        Rectangle {
                            width: 42
                            height: 30
                            radius: Theme.radiusControl
                            color: "transparent"
                            opacity: MprisService.canSeek ? 1.0 : 0.35

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                color: Theme.accentSubtle
                                border.width: Theme.borderWidth
                                border.color: Theme.accentBorder
                                opacity: (MprisService.canSeek && fwdMouse.containsMouse) ? 1.0 : 0.0
                                Behavior on opacity {
                                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                }
                            }

                            transformOrigin: Item.Center
                            scale: (MprisService.canSeek && fwdMouse.pressed) ? Theme.pressScaleButton : 1.0
                            Behavior on scale {
                                NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                            }

                            Row {
                                anchors.centerIn: parent
                                spacing: 2

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "micro"
                                    tabular: true
                                    font.weight: Font.DemiBold
                                    text: "10"
                                    color: (MprisService.canSeek && fwdMouse.containsMouse) ? Theme.accent : Theme.textPrimary
                                }

                                Icon {
                                    id: fwdIcon
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "rotate-cw"
                                    size: 13
                                    color: (MprisService.canSeek && fwdMouse.containsMouse) ? Theme.accent : Theme.textPrimary

                                    SequentialAnimation {
                                        id: fwdSpinAnim
                                        NumberAnimation { target: fwdIcon; property: "rotation"; to: 32; duration: Theme.motionEnabled ? Math.round(110 * Theme.motionScale) : 0; easing.type: Easing.OutCubic }
                                        NumberAnimation { target: fwdIcon; property: "rotation"; to: 0; duration: Theme.motionEnabled ? Math.round(150 * Theme.motionScale) : 0; easing.type: Easing.OutCubic }
                                    }
                                }
                            }

                            MouseArea {
                                id: fwdMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: MprisService.canSeek
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    if (Theme.motionEnabled) fwdSpinAnim.restart();
                                    MprisService.seekRelative(10);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
