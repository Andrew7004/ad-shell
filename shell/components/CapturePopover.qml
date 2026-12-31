import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../i18n"
import "../services"
import "ui"

Loader {
    id: capturePopoverLoader
    readonly property bool isOpen: !LockService.locked && CaptureService.captureOpen
    property bool closing: false

    // Keep the window once it has been opened: mapping a fresh layer surface on every open
    // stalls the first frames by ~120 ms. While closed it stays mapped but empty, with no
    // input region and no keyboard focus.
    // Monitor of the focused workspace, picked when the popover opens (the window is kept)
    property var targetScreen: null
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
        onTriggered: capturePopoverLoader.focusReady = capturePopoverLoader.isOpen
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
    sourceComponent: capturePopoverComponent

    onIsOpenChanged: {
        if (isOpen) {
            targetScreen = ControlCenterService.focusedScreen();
            _syncShown();
        }
        if (isOpen) {
            closing = false;
            if (item && item.playEnter) {
                item.playEnter();
            }
        } else if (CaptureService.overlayOpen || CaptureService.countdownRemaining > 0) {
            // Instant hide when firing a capture so overlay/countdown starts immediately
            closing = false;
        } else if (item && item.playExit) {
            closing = true;
            item.playExit();
        }
        _syncShown();
    }

    Component {
        id: capturePopoverComponent

        // Compact Overlay popover triggered exclusively by shortcut/IPC,
        // centered cleanly beneath the Minimalist Central Island (Screenshot + Screen Recorder).
        PanelWindow {
            id: capPopWin
            screen: capturePopoverLoader.targetScreen

            // No input while closed: the window stays mapped (see warmed)
            mask: Region {
                item: (capturePopoverLoader.isOpen || capturePopoverLoader.closing) ? capPopWin.contentItem : null
            }
            property string activeTab: RecorderService.recording ? "record" : "shot"

            function playEnter() {
                exitAnim.stop();
                bentoColumn.opacity = Theme.motionEnabled ? 0.0 : 1.0;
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
            anchors {
                top: true
            }

            margins {
                top: Theme.popoverTopOffset - 8
            }

            implicitWidth: 276
            implicitHeight: Math.max(1, bentoColumn.implicitHeight + (Theme.bentoPadding * 2)) + 8
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "kj-popover"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: capturePopoverLoader.focusReady
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None

            Item {
                id: keyHandler
                focus: true
                Keys.onEscapePressed: CaptureService.close()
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

                // Uniform Two-Phase Peel: no clip wrapper (intact 16px corners), no scale (zero NativeRendering jitter)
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
                                target: bentoColumn; property: "opacity"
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
                    onFinished: capturePopoverLoader.closing = false
                    NumberAnimation {
                        target: bentoColumn; property: "opacity"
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

                Column {
                    id: bentoColumn
                    opacity: Theme.motionEnabled ? 0.0 : 1.0
                    transform: Translate { y: popoverCard.contentAnimY }
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theme.bentoPadding
                    spacing: Theme.bentoSpacing

                    // Mode switcher: Screenshot | Record Screen (closes on Esc or outside click)
                    BentoCard {
                        pad: 4

                        SegmentedControl {
                            width: parent.width
                            fillWidth: true
                            controlHeight: 26
                            textRole: "caption"
                            model: [
                                { value: "shot", label: Strings.captureTabShot },
                                { value: "record", label: Strings.captureTabRecord }
                            ]
                            currentValue: capPopWin.activeTab
                            onSelected: function(val) { capPopWin.activeTab = val; }
                        }
                    }

                    // Card 1: Direct 1-click capture triggers (Area, Window, Screen)
                    BentoCard {
                        visible: capPopWin.activeTab === "shot"
                        pad: Theme.bentoCardCompactPadding

                        Row {
                            id: modeRow
                            width: parent.width
                            spacing: Theme.space1

                            // With several monitors "Screen" first asks which one (or all of them)
                            property bool pickingScreen: false
                            readonly property var screenList: Quickshell.screens || []
                            readonly property var tiles: {
                                if (!pickingScreen) {
                                    return [
                                        { key: "area", label: Strings.captureModeArea, icon: "crop" },
                                        { key: "window", label: Strings.captureModeWindow, icon: "layout-grid" },
                                        { key: "screen", label: Strings.captureModeScreen, icon: "monitor" }
                                    ];
                                }
                                const out = [];
                                for (let i = 0; i < screenList.length; ++i) {
                                    const s = screenList[i];
                                    const builtin = /^(eDP|LVDS|DSI)/.test(s.name);
                                    // Qt says "Unknown" when the monitor's EDID was not read yet: use the connector name
                                    const model = String(s.model || "").trim();
                                    const known = model.length > 0 && model.toLowerCase() !== "unknown";
                                    out.push({
                                        key: "screen:" + s.name,
                                        label: builtin ? Strings.captureScreenBuiltin : (known ? model : s.name),
                                        icon: builtin ? "laptop" : "monitor"
                                    });
                                }
                                out.push({ key: "screen:", label: Strings.captureScreenAll, icon: "layout-grid" });
                                return out;
                            }
                            readonly property real tileWidth: (width - (Theme.space1 * (tiles.length - 1))) / tiles.length

                            Repeater {
                                model: modeRow.tiles

                                delegate: Rectangle {
                                    required property var modelData

                                    width: parent.tileWidth
                                    height: 48
                                    radius: Theme.bentoRowRadius
                                    color: Theme.surfaceSecondary
                                    border.width: Theme.borderWidth
                                    border.color: tileMouse.containsMouse ? Theme.accentBorder : Theme.railModuleBorder

                                    Behavior on border.color {
                                        ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                    }

                                    // Opacity-only Coral hover wash (zero opaque-to-translucent RGB flash)
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: Theme.accentSubtle
                                        opacity: tileMouse.containsMouse ? 1.0 : 0.0

                                        Behavior on opacity {
                                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    StateOverlay {
                                        hovered: false
                                        pressed: tileMouse.pressed
                                    }

                                    transformOrigin: Item.Center
                                    scale: tileMouse.pressed ? Theme.pressScaleButton : 1.0
                                    Behavior on scale {
                                        NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                                    }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: Theme.space1
                                        transform: Translate {
                                            y: (tileMouse.containsMouse && Theme.motionEnabled) ? -1.5 : 0
                                            Behavior on y {
                                                NumberAnimation {
                                                    duration: Theme.motionEnabled ? Math.round(115 * Theme.motionScale) : 0
                                                    easing.type: Easing.OutCubic
                                                }
                                            }
                                        }

                                        Icon {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            name: modelData.icon
                                            size: 16
                                            color: tileMouse.containsMouse ? Theme.accent : Theme.textPrimary
                                        }

                                        UiText {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: Math.min(implicitWidth, modeRow.tileWidth - 12)
                                            elide: Text.ElideRight
                                            horizontalAlignment: Text.AlignHCenter
                                            role: "caption"
                                            font.weight: Font.Medium
                                            text: modelData.label
                                            color: tileMouse.containsMouse ? Theme.accent : Theme.textPrimary
                                        }
                                    }

                                    MouseArea {
                                        id: tileMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const key = modelData.key;
                                            if (key === "screen" && modeRow.screenList.length > 1) {
                                                modeRow.pickingScreen = true;
                                            } else if (key.indexOf("screen:") === 0) {
                                                modeRow.pickingScreen = false;
                                                CaptureService.captureScreen(key.substring(7));
                                            } else {
                                                CaptureService.startCaptureWithMode(key);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Card 2: Single-row 28px options bar (delay cycle | Copy | Save | close)
                    BentoCard {
                        visible: capPopWin.activeTab === "shot"
                        pad: Theme.bentoCardCompactPadding

                        Row {
                            id: optsRow
                            width: parent.width
                            height: 28
                            spacing: Theme.space1

                            // Cyclic delay button (0 s -> 3 s -> 5 s)
                            Rectangle {
                                id: delayBtn
                                readonly property bool hasDelay: CaptureService.delaySeconds > 0
                                anchors.verticalCenter: parent.verticalCenter
                                height: 26
                                implicitWidth: delayInner.implicitWidth + 12
                                radius: Theme.bentoRowRadius
                                color: Theme.surfaceSecondary
                                border.width: Theme.borderWidth
                                border.color: hasDelay ? Theme.accentBorder : Theme.railModuleBorder

                                Behavior on border.color {
                                    ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: Theme.accentSubtle
                                    opacity: delayBtn.hasDelay ? 1.0 : 0.0
                                    Behavior on opacity {
                                        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                    }
                                }

                                transformOrigin: Item.Center
                                scale: delayMouse.pressed ? Theme.pressScaleButton : 1.0
                                Behavior on scale {
                                    NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                                }

                                StateOverlay {
                                    hovered: delayMouse.containsMouse
                                    pressed: delayMouse.pressed
                                }

                                Row {
                                    id: delayInner
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: "timer"
                                        size: 12
                                        color: delayBtn.hasDelay ? Theme.accent : Theme.textSecondary
                                    }

                                    UiText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        role: "caption"
                                        tabular: true
                                        font.weight: Font.DemiBold
                                        text: CaptureService.delaySeconds + " s"
                                        color: delayBtn.hasDelay ? Theme.accent : Theme.textPrimary
                                    }
                                }

                                MouseArea {
                                    id: delayMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: CaptureService.cycleDelay()
                                }
                            }

                            // Micro-divider 1
                            Rectangle {
                                width: Theme.borderWidth
                                height: 14
                                anchors.verticalCenter: parent.verticalCenter
                                color: Theme.borderSubtle
                            }

                            // Remaining width split evenly between Copy & Save chips
                            readonly property real chipWidth: Math.max(
                                44,
                                Math.floor((optsRow.width - delayBtn.implicitWidth - 1 - (Theme.space1 * 3)) / 2)
                            )

                            Rectangle {
                                width: optsRow.chipWidth
                                height: 26
                                anchors.verticalCenter: parent.verticalCenter
                                radius: Theme.bentoRowRadius
                                color: Theme.surfaceSecondary
                                border.width: Theme.borderWidth
                                border.color: CaptureService.copyToClipboard ? Theme.accentBorder : Theme.railModuleBorder

                                Behavior on border.color {
                                    ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: Theme.accentSubtle
                                    opacity: CaptureService.copyToClipboard ? 1.0 : 0.0
                                    Behavior on opacity {
                                        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                    }
                                }

                                transformOrigin: Item.Center
                                scale: copyMouse.pressed ? Theme.pressScaleButton : 1.0
                                Behavior on scale {
                                    NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                                }

                                StateOverlay {
                                    hovered: copyMouse.containsMouse
                                    pressed: copyMouse.pressed
                                }

                                UiText {
                                    anchors.centerIn: parent
                                    role: "caption"
                                    text: Strings.captureCopyShort
                                    color: CaptureService.copyToClipboard ? Theme.accent : Theme.textSecondary
                                    font.weight: CaptureService.copyToClipboard ? Font.DemiBold : Font.Medium
                                }

                                MouseArea {
                                    id: copyMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: CaptureService.toggleCopy()
                                }
                            }

                            Rectangle {
                                width: optsRow.chipWidth
                                height: 26
                                anchors.verticalCenter: parent.verticalCenter
                                radius: Theme.bentoRowRadius
                                color: Theme.surfaceSecondary
                                border.width: Theme.borderWidth
                                border.color: CaptureService.saveToFile ? Theme.accentBorder : Theme.railModuleBorder

                                Behavior on border.color {
                                    ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: Theme.accentSubtle
                                    opacity: CaptureService.saveToFile ? 1.0 : 0.0
                                    Behavior on opacity {
                                        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                    }
                                }

                                transformOrigin: Item.Center
                                scale: saveMouse.pressed ? Theme.pressScaleButton : 1.0
                                Behavior on scale {
                                    NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                                }

                                StateOverlay {
                                    hovered: saveMouse.containsMouse
                                    pressed: saveMouse.pressed
                                }

                                UiText {
                                    anchors.centerIn: parent
                                    role: "caption"
                                    text: Strings.captureSaveShort
                                    color: CaptureService.saveToFile ? Theme.accent : Theme.textSecondary
                                    font.weight: CaptureService.saveToFile ? Font.DemiBold : Font.Medium
                                }

                                MouseArea {
                                    id: saveMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: CaptureService.toggleSave()
                                }
                            }
                        }
                    }

                    // ========================================================
                    // RECORD SCREEN TAB (Quality, FPS, Area, Audio, Start/Stop)
                    // ========================================================
                    BentoCard {
                        visible: capPopWin.activeTab === "record"
                        pad: 8
                        spacing: 8

                        // Quality (Nativa | 1080p | 720p)
                        Column {
                            width: parent.width
                            spacing: 4

                            UiText {
                                role: "micro"
                                font.weight: Font.DemiBold
                                text: Strings.recorderQualityLabel.toUpperCase()
                                color: Theme.textMuted
                            }

                            SegmentedControl {
                                width: parent.width
                                fillWidth: true
                                controlHeight: 26
                                textRole: "caption"
                                model: [
                                    { value: "ultra", label: Strings.recorderQualityUltra },
                                    { value: "high", label: Strings.recorderQualityHigh },
                                    { value: "compact", label: Strings.recorderQualityCompact }
                                ]
                                currentValue: RecorderService.quality
                                onSelected: function(val) { RecorderService.quality = val; }
                            }
                        }

                        // FPS (60 | 120 | Max)
                        Column {
                            width: parent.width
                            spacing: 4

                            UiText {
                                role: "micro"
                                font.weight: Font.DemiBold
                                text: Strings.recorderFpsLabel.toUpperCase()
                                color: Theme.textMuted
                            }

                            SegmentedControl {
                                width: parent.width
                                fillWidth: true
                                controlHeight: 26
                                tabular: true
                                textRole: "caption"
                                model: [
                                    { value: "60", label: "60" },
                                    { value: "120", label: "120" },
                                    { value: "max", label: Strings.recorderFpsMax + " (" + RecorderService.maxMonitorFps + ")" }
                                ]
                                currentValue: RecorderService.fps
                                onSelected: function(val) { RecorderService.fps = val; }
                            }
                        }

                        // Area (Screen | Region)
                        Column {
                            width: parent.width
                            spacing: 4

                            UiText {
                                role: "micro"
                                font.weight: Font.DemiBold
                                text: Strings.recorderAreaLabel.toUpperCase()
                                color: Theme.textMuted
                            }

                            SegmentedControl {
                                width: parent.width
                                fillWidth: true
                                controlHeight: 26
                                textRole: "caption"
                                enabled: RecorderService.supportsRegion
                                opacity: RecorderService.supportsRegion ? 1.0 : 0.7
                                model: [
                                    { value: "screen", label: Strings.recorderAreaScreen },
                                    { value: "region", label: Strings.recorderAreaRegion }
                                ]
                                currentValue: RecorderService.area
                                onSelected: function(val) {
                                    if (val === "region" && !RecorderService.supportsRegion) return;
                                    RecorderService.area = val;
                                }
                            }

                            UiText {
                                visible: !RecorderService.supportsRegion
                                role: "micro"
                                text: Strings.recorderNoSlurpHint
                                color: Theme.textMuted
                            }
                        }

                        // Audio toggles (System | Microphone)
                        Column {
                            width: parent.width
                            spacing: 4

                            UiText {
                                role: "micro"
                                font.weight: Font.DemiBold
                                text: Strings.recorderAudioLabel.toUpperCase()
                                color: Theme.textMuted
                            }

                            Row {
                                width: parent.width
                                spacing: 6

                                readonly property real btnW: Math.floor((width - 6) / 2)

                                Rectangle {
                                    width: parent.btnW
                                    height: 26
                                    radius: Theme.bentoRowRadius
                                    color: Theme.surfaceSecondary
                                    border.width: Theme.borderWidth
                                    border.color: RecorderService.audioSystem ? Theme.accentBorder : Theme.railModuleBorder

                                    Behavior on border.color {
                                        ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: Theme.accentSubtle
                                        opacity: RecorderService.audioSystem ? 1.0 : 0.0
                                        Behavior on opacity {
                                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    transformOrigin: Item.Center
                                    scale: sysAudM.pressed ? Theme.pressScaleButton : 1.0
                                    Behavior on scale {
                                        NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                                    }

                                    StateOverlay {
                                        hovered: sysAudM.containsMouse
                                        pressed: sysAudM.pressed
                                    }

                                    UiText {
                                        anchors.centerIn: parent
                                        role: "caption"
                                        font.weight: RecorderService.audioSystem ? Font.DemiBold : Font.Medium
                                        text: Strings.recorderAudioSystem
                                        color: RecorderService.audioSystem ? Theme.accent : Theme.textSecondary
                                    }

                                    MouseArea {
                                        id: sysAudM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: RecorderService.toggleAudioSystem()
                                    }
                                }

                                Rectangle {
                                    width: parent.btnW
                                    height: 26
                                    radius: Theme.bentoRowRadius
                                    color: Theme.surfaceSecondary
                                    border.width: Theme.borderWidth
                                    border.color: RecorderService.audioMic ? Theme.accentBorder : Theme.railModuleBorder

                                    Behavior on border.color {
                                        ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: Theme.accentSubtle
                                        opacity: RecorderService.audioMic ? 1.0 : 0.0
                                        Behavior on opacity {
                                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    transformOrigin: Item.Center
                                    scale: micAudM.pressed ? Theme.pressScaleButton : 1.0
                                    Behavior on scale {
                                        NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                                    }

                                    StateOverlay {
                                        hovered: micAudM.containsMouse
                                        pressed: micAudM.pressed
                                    }

                                    UiText {
                                        anchors.centerIn: parent
                                        role: "caption"
                                        font.weight: RecorderService.audioMic ? Font.DemiBold : Font.Medium
                                        text: Strings.recorderAudioMic
                                        color: RecorderService.audioMic ? Theme.accent : Theme.textSecondary
                                    }

                                    MouseArea {
                                        id: micAudM
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: RecorderService.toggleAudioMic()
                                    }
                                }
                            }
                        }

                        // Start / Stop primary button
                        ActionButton {
                            width: parent.width
                            size: "small"
                            variant: RecorderService.recording ? "dangerConfirm" : "primary"
                            enabled: RecorderService.available && !RecorderService.busy
                            text: RecorderService.recording ? Strings.recorderStopBtn : Strings.recorderStartBtn
                            onClicked: RecorderService.toggle()
                        }
                    }
                }
            }
        }
    }
}
