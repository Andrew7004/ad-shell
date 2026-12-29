import QtQuick
import Quickshell
import "../../theme"
import "../../i18n"
import "../../services"
import "../ui"

// Lazy 960x640 Ceramic Coral Image & Video Viewer FloatingWindow (0% idle RAM/CPU when closed).
Item {
    id: mediaRoot

    readonly property bool isOpen: MediaService.open
    property bool closing: false

    Loader {
        id: mediaLoader
        readonly property bool isOpen: mediaRoot.isOpen
        active: mediaRoot.isOpen || mediaRoot.closing
        sourceComponent: mediaWindowComponent

        onActiveChanged: {
            if (!active) {
                MediaService.clearPlaylist();
            }
        }

        onIsOpenChanged: {
            if (isOpen) {
                mediaRoot.closing = false;
                if (item && item.playEnter) {
                    item.playEnter();
                }
            } else if (item && item.playExit) {
                mediaRoot.closing = true;
                item.playExit();
            }
        }
    }

    Component {
        id: mediaWindowComponent

        FloatingWindow {
            id: win

            property real animOpacity: 0.0
            property real animY: -6

            // Image viewport & fullscreen state
            property real zoom: 1.0
            property int rotDeg: 0
            property real panX: 0
            property real panY: 0
            property bool isFullscreen: false

            function toggleFullscreen() {
                isFullscreen = !isFullscreen;
                Quickshell.execDetached(["umbriel", "msg", "window-toggle-fullscreen"]);
            }

            function exitFullscreen() {
                if (!isFullscreen) {
                    return;
                }
                isFullscreen = false;
                Quickshell.execDetached(["umbriel", "msg", "window-toggle-fullscreen"]);
            }

            readonly property string currentPath: MediaService.currentPath
            readonly property string currentName: MediaService.currentName
            readonly property bool isVideo: MediaService.isVideo
            readonly property bool isSvg: MediaService.isSvg
            readonly property bool svgTooLarge: MediaService.svgTooLarge
            readonly property bool isAnimated: MediaService.isAnimated
            readonly property int totalCount: MediaService.playlist.length
            readonly property int curIdx: MediaService.currentIndex
            readonly property bool hasMultiple: totalCount > 1
            property bool invertCanvas: false

            function resetView() {
                zoom = 1.0;
                rotDeg = 0;
                panX = 0;
                panY = 0;
            }

            function stepZoom(factor) {
                const next = Math.max(0.25, Math.min(5.0, Math.round(zoom * factor * 100) / 100));
                zoom = next;
                if (zoom <= 1.01) {
                    panX = 0;
                    panY = 0;
                }
            }

            function rotateClockwise() {
                rotDeg = (rotDeg + 90) % 360;
            }

            function pathToFileUrl(p) {
                if (!p || p.length === 0 || !String(p).startsWith("/")) {
                    return "";
                }
                return "file://" + String(p).split("/").map(function(seg) {
                    return encodeURIComponent(seg);
                }).join("/");
            }

            function formatMs(ms) {
                const totalSec = Math.max(0, Math.floor((Number(ms) || 0) / 1000));
                const h = Math.floor(totalSec / 3600);
                const m = Math.floor((totalSec % 3600) / 60);
                const s = totalSec % 60;
                const mm = m < 10 ? ("0" + m) : String(m);
                const ss = s < 10 ? ("0" + s) : String(s);
                return h > 0 ? (h + ":" + mm + ":" + ss) : (mm + ":" + ss);
            }

            function playEnter() {
                exitAnim.stop();
                if (!Theme.motionEnabled) {
                    animOpacity = 1.0;
                    animY = 0;
                } else {
                    animOpacity = 0.0;
                    animY = -6;
                    enterGate.arm();
                }
                keyHandler.forceActiveFocus();
            }

            EnterGate {
                id: enterGate
                onReady: enterAnim.restart()
            }

            function playExit() {
                enterGate.stop();
                enterAnim.stop();
                if (videoLoader.item && videoLoader.item.stopPlayback) {
                    videoLoader.item.stopPlayback();
                }
                if (!Theme.motionEnabled) {
                    mediaRoot.closing = false;
                } else {
                    exitAnim.restart();
                }
            }

            onCurrentPathChanged: resetView()

            Component.onCompleted: {
                if (MediaService.open) {
                    playEnter();
                }
            }

            title: Strings.mediaViewerTitle + (currentName.length > 0 ? (" · " + currentName) : "")
            implicitWidth: 960
            implicitHeight: 640
            minimumSize: Qt.size(640, 440)
            color: "transparent"
            visible: true

            onVisibleChanged: {
                if (!visible && MediaService.open) {
                    MediaService.close();
                }
            }

            ParallelAnimation {
                id: enterAnim
                NumberAnimation { target: win; property: "animOpacity"; to: 1.0; duration: Theme.animPopoverIn; easing.type: Easing.OutCubic }
                NumberAnimation { target: win; property: "animY"; to: 0; duration: Theme.animPopoverIn; easing.type: Easing.OutCubic }
            }

            ParallelAnimation {
                id: exitAnim
                NumberAnimation { target: win; property: "animOpacity"; to: 0.0; duration: Theme.animPopoverOut; easing.type: Easing.InCubic }
                NumberAnimation { target: win; property: "animY"; to: -4; duration: Theme.animPopoverOut; easing.type: Easing.InCubic }
                onFinished: {
                    if (!MediaService.open) {
                        mediaRoot.closing = false;
                    }
                }
            }

            FocusScope {
                id: keyHandler
                anchors.fill: parent
                focus: true

                Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Escape) {
                        if (win.isFullscreen) {
                            win.exitFullscreen();
                        } else {
                            MediaService.close();
                        }
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_F || event.key === Qt.Key_F11) {
                        win.toggleFullscreen();
                        event.accepted = true;
                        return;
                    }
                    if (win.isVideo && videoLoader.status === Loader.Ready && videoLoader.item) {
                        if (event.key === Qt.Key_Space) {
                            videoLoader.item.togglePlay();
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_M) {
                            videoLoader.item.toggleMute();
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Left && !(event.modifiers & Qt.AltModifier)) {
                            videoLoader.item.seekRelative(-5000);
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Right && !(event.modifiers & Qt.AltModifier)) {
                            videoLoader.item.seekRelative(5000);
                            event.accepted = true;
                            return;
                        }
                    } else {
                        if (event.key === Qt.Key_Plus || event.key === Qt.Key_Equal) {
                            win.stepZoom(1.25);
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Minus) {
                            win.stepZoom(0.8);
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_0) {
                            win.resetView();
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_R) {
                            win.rotateClockwise();
                            event.accepted = true;
                            return;
                        }
                    }

                    if (event.key === Qt.Key_Left && win.hasMultiple) {
                        MediaService.prev();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Right && win.hasMultiple) {
                        MediaService.next();
                        event.accepted = true;
                    }
                }

                CeramicWindowChrome {
                    id: viewerChrome
                    anchors.fill: parent
                    targetWindow: win
                    frameless: win.isFullscreen
                    iconName: win.isVideo ? "film" : "image"
                    title: Strings.mediaViewerTitle
                        + (win.currentName.length > 0 ? (" · " + win.currentName) : "")
                        + (win.hasMultiple ? (" (" + (win.curIdx + 1) + "/" + win.totalCount + ")") : "")
                    opacity: win.animOpacity
                    transform: Translate { y: win.animY }
                    onMinimizeRequested: Quickshell.execDetached(["umbriel", "msg", "window-minimize"])
                    onMaximizeRequested: Quickshell.execDetached(["umbriel", "msg", "window-toggle-maximize"])
                    onCloseRequested: MediaService.close()

                    // Unified ceramic viewport + minimalist bottom bar
                    Rectangle {
                        anchors.fill: parent
                        radius: win.isFullscreen ? 0 : Theme.bentoCardRadius
                        color: Theme.railModuleBg
                        border.width: win.isFullscreen ? 0 : Theme.borderWidth
                        border.color: Theme.borderHairline

                        Column {
                            anchors.fill: parent
                            spacing: 0

                            // ================================================
                            // MEDIA VIEWPORT (Image / Animated GIF / Video)
                            // ================================================
                            Rectangle {
                                id: stageArea
                                width: parent.width
                                height: parent.height - 44
                                color: (!win.isVideo && win.invertCanvas)
                                    ? (Theme.isDark ? Theme.gray100 : Theme.gray800)
                                    : "transparent"
                                clip: true

                                Behavior on color {
                                    ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                }

                                // Static Image viewer
                                Item {
                                    visible: !win.isVideo && !win.isAnimated
                                    anchors.fill: parent

                                    Image {
                                        id: staticImg
                                        anchors.centerIn: parent
                                        width: Math.max(1, stageArea.width - 24)
                                        height: Math.max(1, stageArea.height - 24)
                                        source: (!win.isVideo && !win.isAnimated && !win.svgTooLarge && win.currentPath.length > 0)
                                            ? win.pathToFileUrl(win.currentPath)
                                            : ""
                                        sourceSize: win.isSvg
                                            ? Qt.size(1920, 1080)
                                            : Qt.size(3840, 2160)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        cache: false
                                        smooth: true
                                        rotation: win.rotDeg
                                        scale: win.zoom
                                        transform: Translate { x: win.panX; y: win.panY }

                                        Behavior on scale {
                                            enabled: Theme.motionEnabled
                                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                        }
                                        Behavior on rotation {
                                            enabled: Theme.motionEnabled
                                            NumberAnimation { duration: Theme.animTabSwitch; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    UiText {
                                        visible: win.svgTooLarge || staticImg.status === Image.Error
                                        anchors.centerIn: parent
                                        role: "body"
                                        text: win.svgTooLarge ? Strings.mediaSvgTooLarge : Strings.mediaLoadError
                                        color: Theme.textMuted
                                    }
                                }

                                // Animated GIF viewer
                                Item {
                                    visible: win.isAnimated
                                    anchors.fill: parent

                                    AnimatedImage {
                                        id: animImg
                                        anchors.centerIn: parent
                                        width: stageArea.width - 24
                                        height: stageArea.height - 24
                                        source: (win.isAnimated && win.currentPath.length > 0)
                                            ? win.pathToFileUrl(win.currentPath)
                                            : ""
                                        sourceSize: Qt.size(1920, 1080)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        cache: false
                                        smooth: true
                                        playing: win.isAnimated && MediaService.open && !LockService.locked
                                        rotation: win.rotDeg
                                        scale: win.zoom
                                        transform: Translate { x: win.panX; y: win.panY }
                                    }
                                }

                                // Pan + wheel zoom + right-click fullscreen shortcut for images
                                MouseArea {
                                    visible: !win.isVideo
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                    cursorShape: win.zoom > 1.01
                                        ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                                        : Qt.ArrowCursor

                                    property real lastX: 0
                                    property real lastY: 0

                                    onPressed: function(mouse) {
                                        if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                                            win.toggleFullscreen();
                                            return;
                                        }
                                        lastX = mouse.x;
                                        lastY = mouse.y;
                                        keyHandler.forceActiveFocus();
                                    }
                                    onPositionChanged: function(mouse) {
                                        if (pressed && win.zoom > 1.01) {
                                            win.panX += (mouse.x - lastX) / win.zoom;
                                            win.panY += (mouse.y - lastY) / win.zoom;
                                            lastX = mouse.x;
                                            lastY = mouse.y;
                                        }
                                    }
                                    onDoubleClicked: {
                                        if (win.zoom > 1.01) {
                                            win.resetView();
                                        } else {
                                            win.zoom = 2.0;
                                        }
                                    }
                                    onWheel: function(wheel) {
                                        if (wheel.angleDelta.y > 0) {
                                            win.stepZoom(1.15);
                                        } else if (wheel.angleDelta.y < 0) {
                                            win.stepZoom(0.87);
                                        }
                                    }
                                }

                                // Dynamically loaded QtMultimedia video surface (fails gracefully if qt6-multimedia is absent)
                                Loader {
                                    id: videoLoader
                                    visible: win.isVideo
                                    active: win.isVideo && win.currentPath.length > 0
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    source: active ? Qt.resolvedUrl("MediaVideoSurface.qml") : ""

                                    onLoaded: {
                                        if (item) {
                                            item.sourceUrl = win.pathToFileUrl(win.currentPath);
                                            item.fullscreenRequested.connect(win.toggleFullscreen);
                                        }
                                    }

                                    Connections {
                                        target: win
                                        function onCurrentPathChanged() {
                                            if (win.isVideo && videoLoader.item) {
                                                videoLoader.item.sourceUrl = win.pathToFileUrl(win.currentPath);
                                            }
                                        }
                                    }

                                    Connections {
                                        target: LockService
                                        function onLockedChanged() {
                                            if (LockService.locked && videoLoader.item && videoLoader.item.playing) {
                                                videoLoader.item.togglePlay();
                                            }
                                        }
                                    }
                                }

                                // Graceful fallback when qt6-multimedia is not installed
                                Column {
                                    visible: win.isVideo && videoLoader.status === Loader.Error
                                    anchors.centerIn: parent
                                    spacing: 10

                                    Icon {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        name: "film"
                                        size: 28
                                        color: Theme.textMuted
                                    }

                                    UiText {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 340
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.WordWrap
                                        role: "body"
                                        text: Strings.mediaVideoMissingBackend
                                        color: Theme.textSecondary
                                    }

                                    ActionButton {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        size: "small"
                                        variant: "primary"
                                        text: Strings.mediaOpenExternal
                                        onClicked: {
                                            if (win.currentPath.startsWith("/")) {
                                                Quickshell.execDetached(["xdg-open", "--", win.currentPath]);
                                            }
                                        }
                                    }
                                }
                            }

                            // 1px hairline separator above bottom bar
                            Rectangle {
                                width: parent.width
                                height: 1
                                color: Theme.borderHairline
                            }

                            // ================================================
                            // MINIMALIST 43px BOTTOM CONTROLS BAR
                            // ================================================
                            Item {
                                width: parent.width
                                height: 43

                                // Left: Prev / Next playlist navigation
                                Row {
                                    id: navBtns
                                    visible: win.hasMultiple
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4

                                    Rectangle {
                                        width: 26; height: 26; radius: Theme.bentoRowRadius; color: Theme.surfaceSecondary
                                        border.width: Theme.borderWidth; border.color: Theme.railModuleBorder
                                        StateOverlay { hovered: prevM.containsMouse; pressed: prevM.pressed }
                                        Icon { anchors.centerIn: parent; name: "chevron-left"; size: 14; color: Theme.textPrimary }
                                        MouseArea { id: prevM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: MediaService.prev() }
                                    }

                                    UiText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        role: "micro"
                                        tabular: true
                                        text: (win.curIdx + 1) + " / " + win.totalCount
                                        color: Theme.textMuted
                                    }

                                    Rectangle {
                                        width: 26; height: 26; radius: Theme.bentoRowRadius; color: Theme.surfaceSecondary
                                        border.width: Theme.borderWidth; border.color: Theme.railModuleBorder
                                        StateOverlay { hovered: nextM.containsMouse; pressed: nextM.pressed }
                                        Icon { anchors.centerIn: parent; name: "chevron-right"; size: 14; color: Theme.textPrimary }
                                        MouseArea { id: nextM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: MediaService.next() }
                                    }
                                }

                                // Center (Image mode): Zoom - | 100% | Zoom + | Rotate
                                Row {
                                    visible: !win.isVideo
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Rectangle {
                                        width: 26; height: 26; radius: Theme.bentoRowRadius; color: Theme.surfaceSecondary
                                        border.width: Theme.borderWidth; border.color: Theme.railModuleBorder
                                        StateOverlay { hovered: zoM.containsMouse; pressed: zoM.pressed }
                                        Icon { anchors.centerIn: parent; name: "zoom-out"; size: 13; color: Theme.textPrimary }
                                        MouseArea { id: zoM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.stepZoom(0.8) }
                                    }

                                    Rectangle {
                                        height: 26
                                        width: 48
                                        radius: Theme.bentoRowRadius
                                        color: Theme.surfaceSecondary
                                        border.width: Theme.borderWidth
                                        border.color: Theme.railModuleBorder
                                        StateOverlay { hovered: zrM.containsMouse; pressed: zrM.pressed }
                                        UiText {
                                            anchors.centerIn: parent
                                            role: "micro"
                                            tabular: true
                                            font.weight: Font.DemiBold
                                            text: Math.round(win.zoom * 100) + "%"
                                            color: Theme.textPrimary
                                        }
                                        MouseArea { id: zrM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.resetView() }
                                    }

                                    Rectangle {
                                        width: 26; height: 26; radius: Theme.bentoRowRadius; color: Theme.surfaceSecondary
                                        border.width: Theme.borderWidth; border.color: Theme.railModuleBorder
                                        StateOverlay { hovered: ziM.containsMouse; pressed: ziM.pressed }
                                        Icon { anchors.centerIn: parent; name: "zoom-in"; size: 13; color: Theme.textPrimary }
                                        MouseArea { id: ziM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.stepZoom(1.25) }
                                    }

                                    Rectangle {
                                        width: 26; height: 26; radius: Theme.bentoRowRadius; color: Theme.surfaceSecondary
                                        border.width: Theme.borderWidth; border.color: Theme.railModuleBorder
                                        StateOverlay { hovered: rotM.containsMouse; pressed: rotM.pressed }
                                        Icon { anchors.centerIn: parent; name: "rotate-cw"; size: 13; color: Theme.textPrimary }
                                        MouseArea { id: rotM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.rotateClockwise() }
                                    }

                                    // Contrast backdrop toggle for dark/light/transparent SVGs and PNGs
                                    Rectangle {
                                        width: 26; height: 26; radius: Theme.bentoRowRadius
                                        color: win.invertCanvas ? Theme.accentSubtle : Theme.surfaceSecondary
                                        border.width: Theme.borderWidth
                                        border.color: win.invertCanvas ? Theme.accentBorder : Theme.railModuleBorder
                                        StateOverlay { hovered: bgM.containsMouse; pressed: bgM.pressed }
                                        Icon {
                                            anchors.centerIn: parent
                                            name: (Theme.isDark !== win.invertCanvas) ? "sun" : "moon"
                                            size: 13
                                            color: win.invertCanvas ? Theme.accent : Theme.textPrimary
                                        }
                                        MouseArea {
                                            id: bgM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: win.invertCanvas = !win.invertCanvas
                                        }
                                    }
                                }

                                // Center (Video mode): Play/Pause + Coral Seek Bar + Timestamp + Mute
                                Row {
                                    visible: win.isVideo && videoLoader.status === Loader.Ready && Boolean(videoLoader.item)
                                    anchors.centerIn: parent
                                    spacing: 8

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 26; height: 26; radius: Theme.bentoRowRadius
                                        color: Theme.accentSubtle
                                        border.width: Theme.borderWidth; border.color: Theme.accentBorder
                                        StateOverlay { hovered: ppM.containsMouse; pressed: ppM.pressed }
                                        Icon {
                                            anchors.centerIn: parent
                                            name: (videoLoader.item && videoLoader.item.playing) ? "pause" : "play"
                                            size: 13
                                            color: Theme.accent
                                        }
                                        MouseArea {
                                            id: ppM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (videoLoader.item) videoLoader.item.togglePlay()
                                        }
                                    }

                                    UiText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        role: "micro"
                                        tabular: true
                                        text: win.formatMs(videoLoader.item ? videoLoader.item.positionMs : 0)
                                        color: Theme.textSecondary
                                    }

                                    Item {
                                        id: seekTrack
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 260
                                        height: 20

                                        readonly property real ratio: {
                                            const dur = videoLoader.item ? videoLoader.item.durationMs : 0;
                                            const pos = videoLoader.item ? videoLoader.item.positionMs : 0;
                                            return dur > 0 ? Math.max(0, Math.min(1, pos / dur)) : 0;
                                        }

                                        Rectangle {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            height: 4
                                            radius: 2
                                            color: Theme.surfaceTrack

                                            Rectangle {
                                                width: Math.round(parent.width * seekTrack.ratio)
                                                height: parent.height
                                                radius: 2
                                                color: Theme.accent
                                            }
                                        }

                                        Rectangle {
                                            width: 10
                                            height: 10
                                            radius: 5
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: Math.max(0, Math.min(parent.width - width, Math.round(parent.width * seekTrack.ratio) - 5))
                                            color: Theme.accent
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            function seekFromX(mx) {
                                                if (!videoLoader.item || videoLoader.item.durationMs <= 0) return;
                                                const r = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                                                videoLoader.item.seekTo(r * videoLoader.item.durationMs);
                                            }
                                            onPressed: function(mouse) { seekFromX(mouse.x); }
                                            onPositionChanged: function(mouse) { if (pressed) seekFromX(mouse.x); }
                                        }
                                    }

                                    UiText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        role: "micro"
                                        tabular: true
                                        text: win.formatMs(videoLoader.item ? videoLoader.item.durationMs : 0)
                                        color: Theme.textMuted
                                    }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 26; height: 26; radius: Theme.bentoRowRadius
                                        color: (videoLoader.item && videoLoader.item.muted) ? Theme.dangerSubtle : Theme.surfaceSecondary
                                        border.width: Theme.borderWidth
                                        border.color: (videoLoader.item && videoLoader.item.muted) ? Theme.dangerBorder : Theme.railModuleBorder
                                        StateOverlay { hovered: vmM.containsMouse; pressed: vmM.pressed }
                                        Icon {
                                            anchors.centerIn: parent
                                            name: (videoLoader.item && videoLoader.item.muted) ? "volume-x" : "volume-2"
                                            size: 13
                                            color: (videoLoader.item && videoLoader.item.muted) ? Theme.danger : Theme.textSecondary
                                        }
                                        MouseArea {
                                            id: vmM
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: if (videoLoader.item) videoLoader.item.toggleMute()
                                        }
                                    }
                                }

                                // Right: Fullscreen toggle button (F / F11 / right-click / Esc to exit)
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 26; height: 26; radius: Theme.bentoRowRadius
                                    color: win.isFullscreen ? Theme.accentSubtle : Theme.surfaceSecondary
                                    border.width: Theme.borderWidth
                                    border.color: win.isFullscreen ? Theme.accentBorder : Theme.railModuleBorder
                                    StateOverlay { hovered: fsM.containsMouse; pressed: fsM.pressed }
                                    Icon {
                                        anchors.centerIn: parent
                                        name: win.isFullscreen ? "minimize-2" : "maximize-2"
                                        size: 13
                                        color: win.isFullscreen ? Theme.accent : (fsM.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                    }
                                    MouseArea {
                                        id: fsM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: win.toggleFullscreen()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
