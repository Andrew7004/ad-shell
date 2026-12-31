import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../i18n"
import "../../services"
import "../ui"

Loader {
    id: controlCenterLoader
    readonly property bool isOpen: ControlCenterService.activePopover === "control"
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
        onTriggered: controlCenterLoader.focusReady = controlCenterLoader.isOpen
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
    sourceComponent: controlCenterComponent

    onIsOpenChanged: {
        if (isOpen) {
            _syncShown();
        }
        if (isOpen) {
            closing = false;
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
        id: controlCenterComponent

        PanelWindow {
            id: overlayWindow
            screen: ControlCenterService.popoverScreen

            property string pendingPowerAction: "" // "" | "reboot" | "shutdown"
            readonly property string subView: ControlCenterService.activeSubView

            property string renderedSubView: ""
            property bool subViewTransitioning: false

            function _triggerSubViewRefresh(target) {
                if (target === "wifi") {
                    NetworkService.onPopoverOpened();
                } else if (target === "bluetooth") {
                    BluetoothService.onPopoverOpened();
                } else if (target === "audio") {
                    AudioService.refreshMixer();
                }
            }

            function playEnter() {
                pendingPowerAction = "";
                popoverCard.heightAnimEnabled = false;
                pushAnim.stop();
                popAnim.stop();
                subViewTransitioning = false;
                if (subView.length > 0) {
                    renderedSubView = subView;
                    mainView.visible = false;
                    mainView.x = -Theme.animDepthRetreat;
                    mainView.opacity = 0.0;
                    subViewHost.x = 0;
                    subViewHost.opacity = 1.0;
                    Qt.callLater(function() { overlayWindow._triggerSubViewRefresh(overlayWindow.subView); });
                } else {
                    renderedSubView = "";
                    mainView.visible = true;
                    mainView.x = 0;
                    mainView.opacity = 1.0;
                    subViewHost.x = Theme.animPushDistance;
                    subViewHost.opacity = 0.0;
                }
                exitAnim.stop();
                viewStage.opacity = Theme.motionEnabled ? 0.0 : 1.0;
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
                pendingPowerAction = "";
                popoverCard.heightAnimEnabled = false;
                pushAnim.stop();
                popAnim.stop();
                subViewTransitioning = false;
                enterAnim.stop();
                exitAnim.restart();
            }

            function focusRootKeys() {
                keyHandler.forceActiveFocus();
            }

            onSubViewChanged: {
                pendingPowerAction = "";
                popoverCard.heightAnimEnabled = true;
                keyHandler.forceActiveFocus();
                pushAnim.stop();
                popAnim.stop();

                if (subView.length > 0) {
                    // Push: Main -> Wi-Fi / Bluetooth
                    renderedSubView = subView;
                    subViewTransitioning = true;
                    subViewHost.x = Theme.animPushDistance;
                    subViewHost.opacity = 0.0;
                    mainView.visible = true;
                    mainView.x = 0;
                    mainView.opacity = 1.0;
                    pushAnim.restart();
                } else if (renderedSubView.length > 0) {
                    // Pop: Wi-Fi / Bluetooth -> Main
                    subViewTransitioning = true;
                    mainView.visible = true;
                    mainView.x = -Theme.animDepthRetreat;
                    mainView.opacity = 0.0;
                    subViewHost.x = 0;
                    subViewHost.opacity = 1.0;
                    popAnim.restart();
                }
            }

            Component.onCompleted: playEnter()
            Component.onDestruction: BluetoothService.stopScan()
            // Called by the loader when the closed window is emptied: stop the Bluetooth scan
            // and unload the sub-view (e.g. the audio mixer watch)
            function clearOnHide() {
                BluetoothService.stopScan();
                renderedSubView = "";
            }

            anchors {
                top: true
                left: true
                right: true
            }

            margins {
                top: Theme.popoverTopOffset - 8
            }

            // Constant layer-shell height prevents per-frame Wayland surface/EGL reallocations during sub-view height animations
            implicitHeight: 500
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            // Pass clicks outside the card through to PopoverBackdrop; keeps TopBar 100% uncovered
            mask: Region {
                item: (controlCenterLoader.isOpen || controlCenterLoader.closing) ? popoverCard : null
            }

            WlrLayershell.namespace: "kj-popover"
            WlrLayershell.layer: WlrLayer.Overlay
            // Release keyboard focus immediately when dismissing (even during exitAnim)
            WlrLayershell.keyboardFocus: controlCenterLoader.focusReady
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None

            Item {
                id: keyHandler
                focus: true
                Keys.onEscapePressed: {
                    if (activeSubLoader.item && activeSubLoader.item.clearPendingPassword && activeSubLoader.item.clearPendingPassword()) {
                        keyHandler.forceActiveFocus();
                    } else if (overlayWindow.pendingPowerAction.length > 0) {
                        overlayWindow.pendingPowerAction = "";
                    } else if (ControlCenterService.activeSubView.length > 0) {
                        ControlCenterService.closeSubView();
                    } else {
                        ControlCenterService.hide();
                    }
                }
            }

            SurfaceCard {
                id: popoverCard
                bento: true
                x: Math.max(Theme.barSideMargin, parent.width - width - Theme.barSideMargin)
                y: 8
                width: Theme.popoverControlCenterWidth
                property bool heightAnimEnabled: false
                // Immediate height on initial open; smooth transition in parallel with push/pop sub-views
                readonly property real targetContentHeight: (overlayWindow.subView.length > 0 && activeSubLoader.item)
                    ? Math.max(150, Math.min(460, activeSubLoader.item.implicitHeight))
                    : mainView.implicitHeight
                height: targetContentHeight + (Theme.bentoPadding * 2)

                Behavior on height {
                    enabled: popoverCard.heightAnimEnabled && Theme.motionEnabled
                    NumberAnimation { duration: 165; easing.type: Easing.OutCubic }
                }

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
                                target: viewStage; property: "opacity"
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
                    onFinished: controlCenterLoader.closing = false
                    NumberAnimation {
                        target: viewStage; property: "opacity"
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

                // Consume clicks inside the Hub
                MouseArea {
                    anchors.fill: parent
                }

                // Push/Pop choreography animations (180Hz GPU-cheap, zero surface resize, zero scale text jitter)
                ParallelAnimation {
                    id: pushAnim
                    onFinished: {
                        overlayWindow.subViewTransitioning = false;
                        mainView.visible = false;
                        overlayWindow._triggerSubViewRefresh(overlayWindow.renderedSubView);
                    }
                    NumberAnimation {
                        target: mainView; property: "x"
                        from: 0; to: -Theme.animDepthRetreat
                        duration: Theme.animViewPush; easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: mainView; property: "opacity"
                        from: 1.0; to: 0.0
                        duration: Math.round(Theme.animViewPush * 0.45); easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: subViewHost; property: "x"
                        from: Theme.animPushDistance; to: 0
                        duration: Theme.animViewPush; easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: subViewHost; property: "opacity"
                        from: 0.0; to: 1.0
                        duration: Theme.animViewPush; easing.type: Easing.OutCubic
                    }
                }

                ParallelAnimation {
                    id: popAnim
                    onFinished: {
                        overlayWindow.renderedSubView = "";
                        overlayWindow.subViewTransitioning = false;
                        subViewHost.x = Theme.animPushDistance;
                        subViewHost.opacity = 0.0;
                        mainView.x = 0;
                        mainView.opacity = 1.0;
                    }
                    NumberAnimation {
                        target: subViewHost; property: "x"
                        from: 0; to: Theme.animPushDistance
                        duration: Theme.animViewPop; easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: subViewHost; property: "opacity"
                        from: 1.0; to: 0.0
                        duration: Theme.animViewPop; easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: mainView; property: "x"
                        from: -Theme.animDepthRetreat; to: 0
                        duration: Theme.animViewPop; easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: mainView; property: "opacity"
                        from: 0.0; to: 1.0
                        duration: Theme.animViewPop; easing.type: Easing.OutCubic
                    }
                }

                Item {
                    id: viewStage
                    anchors.fill: parent
                    anchors.margins: Theme.bentoPadding
                    clip: true
                    opacity: Theme.motionEnabled ? 0.0 : 1.0
                    transform: Translate { y: popoverCard.contentAnimY }

                    // ========================================================
                    // MAIN VIEW: Card 1 (Connectivity) + Card 2 (Audio) + Card 3 (Theme & Power)
                    // ========================================================
                    Column {
                        id: mainView
                        width: parent.width
                        spacing: Theme.bentoSpacing
                        transformOrigin: Item.Center

                        // Card 1: Connectivity (2 full-width stacked rows: Network + Bluetooth)
                        BentoCard {
                            pad: Theme.bentoCardCompactPadding

                            Column {
                                width: parent.width
                                spacing: Theme.bentoSpacing

                                // Row 1: Network (split tile: left toggles Wi-Fi, right 42x46 zone opens submenu)
                                Rectangle {
                                    id: netTile
                                    width: parent.width
                                    height: 46
                                    radius: Theme.radiusControl
                                    color: Theme.surfaceSecondary
                                    border.width: 0

                                    readonly property bool isOn: NetworkService.connectionType !== "none" || NetworkService.wifiEnabled

                                    Row {
                                        anchors.fill: parent
                                        spacing: 0

                                        // Left toggle zone
                                        Rectangle {
                                            width: parent.width - 43
                                            height: parent.height
                                            radius: Theme.radiusControl
                                            color: "transparent"

                                            StateOverlay {
                                                hovered: netToggleMouse.containsMouse
                                                pressed: netToggleMouse.pressed
                                            }

                                            Rectangle {
                                                id: netTileBadge
                                                anchors.left: parent.left
                                                anchors.leftMargin: 8
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 26
                                                height: 26
                                                radius: Theme.bentoRowRadius
                                                color: netTile.isOn
                                                    ? Theme.accentSubtle
                                                    : Theme.iconBadgeIdleBg

                                                Icon {
                                                    anchors.centerIn: parent
                                                    name: NetworkService.connectionType === "ethernet"
                                                        ? "network"
                                                        : (NetworkService.wifiEnabled ? "wifi" : "wifi-off")
                                                    size: 16
                                                    color: netTile.isOn
                                                        ? Theme.accent
                                                        : Theme.textSecondary
                                                }
                                            }

                                            Column {
                                                anchors.left: netTileBadge.right
                                                anchors.leftMargin: 8
                                                anchors.right: parent.right
                                                anchors.rightMargin: 6
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 0

                                                UiText {
                                                    width: parent.width
                                                    role: "body"
                                                    font.weight: Font.DemiBold
                                                    text: Strings.networkTitle
                                                    color: Theme.textPrimary
                                                    elide: Text.ElideRight
                                                }

                                                UiText {
                                                    width: parent.width
                                                    role: "micro"
                                                    text: {
                                                        if (!NetworkService.available) {
                                                            return Strings.networkDisconnected;
                                                        }
                                                        if (NetworkService.connectionType === "ethernet") {
                                                            return Strings.networkEthernet;
                                                        }
                                                        if (NetworkService.connectionType === "wifi") {
                                                            return NetworkService.activeName || Strings.networkWifi;
                                                        }
                                                        return NetworkService.wifiEnabled
                                                            ? Strings.networkDisconnected
                                                            : Strings.bluetoothOff;
                                                    }
                                                    color: Theme.textMuted
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            MouseArea {
                                                id: netToggleMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                enabled: NetworkService.available && !NetworkService.busy
                                                onClicked: NetworkService.toggleWifi()
                                            }
                                        }

                                        // Subtle vertical hairline separating toggle from submenu trigger
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 1
                                            height: 22
                                            color: Theme.borderHairline
                                        }

                                        // Generous 42x46 right chevron zone
                                        Rectangle {
                                            width: 42
                                            height: parent.height
                                            radius: Theme.radiusControl
                                            color: "transparent"

                                            StateOverlay {
                                                hovered: netArrowMouse.containsMouse
                                                pressed: netArrowMouse.pressed
                                            }

                                            Icon {
                                                anchors.centerIn: parent
                                                name: "chevron-right"
                                                size: 15
                                                color: netArrowMouse.containsMouse ? Theme.accent : Theme.textMuted

                                                transform: Translate {
                                                    x: netArrowMouse.containsMouse ? 2 : 0
                                                    Behavior on x {
                                                        NumberAnimation {
                                                            duration: Theme.motionEnabled ? Math.round(115 * Theme.motionScale) : 0
                                                            easing.type: Easing.OutCubic
                                                        }
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: netArrowMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: ControlCenterService.openSubView("wifi")
                                            }
                                        }
                                    }
                                }

                                // Row 2: Bluetooth (split tile: left toggles power, right 42x46 zone opens submenu)
                                Rectangle {
                                    id: btTile
                                    width: parent.width
                                    height: 46
                                    radius: Theme.radiusControl
                                    color: Theme.surfaceSecondary
                                    border.width: 0

                                    readonly property bool isOn: BluetoothService.available && BluetoothService.powered

                                    Row {
                                        anchors.fill: parent
                                        spacing: 0

                                        // Left toggle zone
                                        Rectangle {
                                            width: parent.width - 43
                                            height: parent.height
                                            radius: Theme.radiusControl
                                            color: "transparent"

                                            StateOverlay {
                                                hovered: btToggleMouse.containsMouse
                                                pressed: btToggleMouse.pressed
                                            }

                                            Rectangle {
                                                id: btTileBadge
                                                anchors.left: parent.left
                                                anchors.leftMargin: 8
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 26
                                                height: 26
                                                radius: Theme.bentoRowRadius
                                                color: btTile.isOn
                                                    ? Theme.accentSubtle
                                                    : Theme.iconBadgeIdleBg

                                                Icon {
                                                    anchors.centerIn: parent
                                                    name: !BluetoothService.powered
                                                        ? "bluetooth-off"
                                                        : (BluetoothService.hasConnectedDevice ? "bluetooth-connected" : "bluetooth")
                                                    size: 16
                                                    color: btTile.isOn
                                                        ? Theme.accent
                                                        : Theme.textSecondary
                                                }
                                            }

                                            Column {
                                                anchors.left: btTileBadge.right
                                                anchors.leftMargin: 8
                                                anchors.right: parent.right
                                                anchors.rightMargin: 6
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 0

                                                UiText {
                                                    width: parent.width
                                                    role: "body"
                                                    font.weight: Font.DemiBold
                                                    text: Strings.bluetoothTitle
                                                    color: Theme.textPrimary
                                                    elide: Text.ElideRight
                                                }

                                                UiText {
                                                    width: parent.width
                                                    role: "micro"
                                                    text: {
                                                        if (!BluetoothService.available || !BluetoothService.powered) {
                                                            return Strings.bluetoothOff;
                                                        }
                                                        if (BluetoothService.connectedDevice) {
                                                            return BluetoothService.connectedDevice.name;
                                                        }
                                                        return Strings.bluetoothOn;
                                                    }
                                                    color: Theme.textMuted
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            MouseArea {
                                                id: btToggleMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                enabled: BluetoothService.available && !BluetoothService.busy
                                                onClicked: BluetoothService.togglePower()
                                            }
                                        }

                                        // Subtle vertical hairline separating toggle from submenu trigger
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 1
                                            height: 22
                                            color: Theme.borderHairline
                                        }

                                        // Generous 42x46 right chevron zone
                                        Rectangle {
                                            width: 42
                                            height: parent.height
                                            radius: Theme.radiusControl
                                            color: "transparent"

                                            StateOverlay {
                                                hovered: btArrowMouse.containsMouse
                                                pressed: btArrowMouse.pressed
                                            }

                                            Icon {
                                                anchors.centerIn: parent
                                                name: "chevron-right"
                                                size: 15
                                                color: btArrowMouse.containsMouse ? Theme.accent : Theme.textMuted

                                                transform: Translate {
                                                    x: btArrowMouse.containsMouse ? 2 : 0
                                                    Behavior on x {
                                                        NumberAnimation {
                                                            duration: Theme.motionEnabled ? Math.round(115 * Theme.motionScale) : 0
                                                            easing.type: Easing.OutCubic
                                                        }
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: btArrowMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: ControlCenterService.openSubView("bluetooth")
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Card 2: Audio (vertical breathing room + single-line elided sink)
                        BentoCard {
                            visible: AudioService.available
                            padV: 10
                            spacing: 5

                            Item {
                                width: parent.width
                                height: 24

                                Rectangle {
                                    id: muteBtn
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 24
                                    height: 24
                                    radius: Theme.bentoRowRadius
                                    color: "transparent"

                                    StateOverlay {
                                        hovered: muteMouse.containsMouse
                                        pressed: muteMouse.pressed
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        name: AudioService.muted
                                            ? "volume-x"
                                            : (AudioService.volumePercent < 40 ? "volume-1" : "volume-2")
                                        size: 16
                                        color: AudioService.muted ? Theme.textMuted : Theme.textPrimary
                                    }

                                    MouseArea {
                                        id: muteMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: AudioService.toggleMute(false)
                                    }
                                }

                                Item {
                                    id: volTrackArea
                                    anchors.left: muteBtn.right
                                    anchors.leftMargin: Theme.space2
                                    anchors.right: volPctLabel.left
                                    anchors.rightMargin: Theme.space2
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 20

                                    readonly property real ratio: AudioService.muted
                                        ? 0
                                        : Math.max(0, Math.min(1, AudioService.volume))

                                    Rectangle {
                                        id: volTrackBg
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        height: 4
                                        radius: 2
                                        color: Theme.surfaceTrack

                                        Rectangle {
                                            width: Math.round(parent.width * volTrackArea.ratio)
                                            height: parent.height
                                            radius: 2
                                            color: Theme.accent

                                            Behavior on width {
                                                enabled: !volDragMouse.pressed && Theme.motionEnabled
                                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                                            }
                                        }
                                    }

                                    Item {
                                        width: 10
                                        height: 10
                                        anchors.verticalCenter: volTrackBg.verticalCenter
                                        x: Math.max(0, Math.min(parent.width - width, Math.round(parent.width * volTrackArea.ratio) - (width / 2)))

                                        Behavior on x {
                                            enabled: !volDragMouse.pressed && Theme.motionEnabled
                                            NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                                        }

                                        // Concentric press halo
                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 20
                                            height: 20
                                            radius: 10
                                            color: Theme.stateTint
                                            opacity: volDragMouse.pressed ? 0.14 : 0.0

                                            Behavior on opacity {
                                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                                            }
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 5
                                            color: Theme.accent
                                            transformOrigin: Item.Center
                                            scale: Theme.motionEnabled
                                                ? (volDragMouse.pressed ? 1.32 : (volDragMouse.containsMouse ? 1.18 : 1.0))
                                                : 1.0

                                            Behavior on scale {
                                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: volDragMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        function applyX(mx) {
                                            const r = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                                            AudioService.setVolume(r, false);
                                        }
                                        onPressed: function(mouse) { applyX(mouse.x); }
                                        onPositionChanged: function(mouse) {
                                            if (pressed) {
                                                applyX(mouse.x);
                                            }
                                        }
                                        onWheel: function(wheel) {
                                            if (wheel.angleDelta.y > 0) {
                                                AudioService.stepVolume(0.05);
                                            } else if (wheel.angleDelta.y < 0) {
                                                AudioService.stepVolume(-0.05);
                                            }
                                        }
                                    }
                                }

                                UiText {
                                    id: volPctLabel
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 34
                                    horizontalAlignment: Text.AlignRight
                                    role: "body"
                                    tabular: true
                                    font.weight: Font.DemiBold
                                    text: (AudioService.muted ? 0 : AudioService.volumePercent) + "%"
                                    color: AudioService.muted ? Theme.textMuted : Theme.textPrimary
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: 24
                                radius: Theme.bentoRowRadius
                                color: "transparent"

                                StateOverlay {
                                    hovered: audioSubMouse.containsMouse
                                    pressed: audioSubMouse.pressed
                                }

                                UiText {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 32
                                    anchors.right: audioChev.left
                                    anchors.rightMargin: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "micro"
                                    text: AudioService.sinkName || Strings.audioDefaultOutput
                                    color: audioSubMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                                    elide: Text.ElideRight
                                }

                                Icon {
                                    id: audioChev
                                    anchors.right: parent.right
                                    anchors.rightMargin: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "chevron-right"
                                    size: 14
                                    color: audioSubMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary

                                    transform: Translate {
                                        x: (audioSubMouse.containsMouse && Theme.motionEnabled) ? 2 : 0
                                        Behavior on x {
                                            NumberAnimation {
                                                duration: Theme.motionEnabled ? Math.round(115 * Theme.motionScale) : 0
                                                easing.type: Easing.OutCubic
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: audioSubMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ControlCenterService.openSubView("audio")
                                }
                            }
                        }

                        // Card 3: Power & Session (2x2 grid OR inline safety confirmation in fixed 88px slot)
                        BentoCard {
                            pad: Theme.bentoCardCompactPadding
                            spacing: 0

                            // Fixed 88px slot: 2x2 session grid OR inline confirmation (zero height jump)
                            Item {
                                width: parent.width
                                height: 88

                                GridLayout {
                                    id: sessionRow
                                    readonly property bool shown: overlayWindow.pendingPowerAction.length === 0
                                    visible: opacity > 0.01
                                    enabled: shown
                                    anchors.fill: parent
                                    columns: 2
                                    columnSpacing: Theme.space1
                                    rowSpacing: Theme.space1
                                    opacity: shown ? 1.0 : 0.0

                                    transform: Translate {
                                        y: sessionRow.shown ? 0 : -4
                                        Behavior on y {
                                            NumberAnimation { duration: Theme.animInlineSwap; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    Behavior on opacity {
                                        NumberAnimation { duration: Theme.animInlineSwap; easing.type: Easing.OutCubic }
                                    }

                                    Repeater {
                                        model: [
                                            { key: "lock", label: Strings.sessionLock, icon: "lock", danger: false },
                                            { key: "suspend", label: Strings.sessionSuspend, icon: "moon", danger: false },
                                            { key: "reboot", label: Strings.sessionReboot, icon: "rotate-ccw", danger: false },
                                            { key: "shutdown", label: Strings.sessionShutdown, icon: "power", danger: true }
                                        ]

                                        delegate: Rectangle {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: Theme.bentoRowRadius
                                            color: Theme.surfaceSecondary
                                            border.width: 0

                                            StateOverlay {
                                                hovered: sessMouse.containsMouse
                                                pressed: sessMouse.pressed
                                                tintColor: modelData.danger ? Theme.danger : Theme.stateTint
                                                hoverOpacity: modelData.danger ? 0.14 : Theme.stateHoverOpacity
                                                pressOpacity: modelData.danger ? 0.22 : Theme.statePressOpacity
                                            }

                                            transformOrigin: Item.Center
                                            scale: sessMouse.pressed ? Theme.pressScaleButton : 1.0
                                            Behavior on scale {
                                                NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                                            }

                                            Row {
                                                anchors.centerIn: parent
                                                spacing: 6

                                                Icon {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    name: modelData.icon
                                                    size: 16
                                                    color: (modelData.danger && sessMouse.containsMouse)
                                                        ? Theme.danger
                                                        : Theme.textPrimary
                                                }

                                                UiText {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    role: "caption"
                                                    font.weight: Font.Medium
                                                    text: modelData.label
                                                    color: (modelData.danger && sessMouse.containsMouse)
                                                        ? Theme.danger
                                                        : Theme.textPrimary
                                                }
                                            }

                                            MouseArea {
                                                id: sessMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (modelData.key === "lock") {
                                                        ControlCenterService.lock();
                                                    } else if (modelData.key === "suspend") {
                                                        ControlCenterService.suspend();
                                                    } else if (modelData.key === "reboot" || modelData.key === "shutdown") {
                                                        overlayWindow.pendingPowerAction = modelData.key;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Inline safety confirmation (replaces only the 44px power row)
                                Item {
                                    id: powerConfirmRow
                                    readonly property bool shown: overlayWindow.pendingPowerAction.length > 0
                                    visible: opacity > 0.01
                                    enabled: shown
                                    anchors.fill: parent
                                    opacity: shown ? 1.0 : 0.0

                                    transform: Translate {
                                        y: powerConfirmRow.shown ? 0 : 5
                                        Behavior on y {
                                            NumberAnimation { duration: Theme.animInlineSwap; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    Behavior on opacity {
                                        NumberAnimation { duration: Theme.animInlineSwap; easing.type: Easing.OutCubic }
                                    }

                                    UiText {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 4
                                        anchors.right: confirmBtns.left
                                        anchors.rightMargin: Theme.space2
                                        anchors.verticalCenter: parent.verticalCenter
                                        role: "body"
                                        font.weight: Font.DemiBold
                                        text: overlayWindow.pendingPowerAction === "reboot"
                                            ? Strings.sessionConfirmReboot
                                            : Strings.sessionConfirmShutdown
                                        color: Theme.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    Row {
                                        id: confirmBtns
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: Theme.space1

                                        Rectangle {
                                            height: 28
                                            implicitWidth: cancelLabel.implicitWidth + 16
                                            radius: Theme.bentoRowRadius
                                            color: Theme.surfaceSecondary

                                            StateOverlay {
                                                hovered: cancelMouse.containsMouse
                                                pressed: cancelMouse.pressed
                                            }

                                            UiText {
                                                id: cancelLabel
                                                anchors.centerIn: parent
                                                role: "caption"
                                                font.weight: Font.Medium
                                                text: Strings.sessionCancel
                                                color: Theme.textPrimary
                                            }

                                            MouseArea {
                                                id: cancelMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: overlayWindow.pendingPowerAction = ""
                                            }
                                        }

                                        Rectangle {
                                            height: 28
                                            implicitWidth: confirmLabel.implicitWidth + 16
                                            radius: Theme.bentoRowRadius
                                            color: confirmMouse.containsMouse ? Theme.danger : Theme.dangerSubtle
                                            border.width: Theme.borderWidth
                                            border.color: Theme.dangerBorder

                                            UiText {
                                                id: confirmLabel
                                                anchors.centerIn: parent
                                                role: "caption"
                                                font.weight: Font.DemiBold
                                                text: Strings.sessionConfirmAction
                                                color: confirmMouse.containsMouse ? Theme.gray50 : Theme.danger
                                            }

                                            MouseArea {
                                                id: confirmMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    const act = overlayWindow.pendingPowerAction;
                                                    overlayWindow.pendingPowerAction = "";
                                                    if (act === "reboot") {
                                                        ControlCenterService.reboot();
                                                    } else if (act === "shutdown") {
                                                        ControlCenterService.shutdown();
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ========================================================
                    // LAZY INLINE SUB-VIEWS (fixed-height stage; inner ListViews scroll with fixed headers)
                    // ========================================================
                    Item {
                        id: subViewHost
                        width: parent.width
                        height: parent.height
                        visible: overlayWindow.renderedSubView.length > 0
                        clip: true

                        Loader {
                            id: activeSubLoader
                            active: overlayWindow.renderedSubView.length > 0
                            width: subViewHost.width
                            sourceComponent: overlayWindow.renderedSubView === "wifi"
                                ? wifiSubComponent
                                : (overlayWindow.renderedSubView === "audio" ? audioSubComponent : btSubComponent)
                        }
                    }
                }
            }

            // ================================================================
            // LAZY COMPONENT: WI-FI SUB-VIEW
            // ================================================================
            Component {
                id: wifiSubComponent

                Column {
                    id: wifiSubRoot
                    width: parent ? parent.width : 0
                    spacing: Theme.bentoSpacing

                    property string pendingWifiSsid: ""

                    readonly property var visibleWifiNetworks: {
                        const list = NetworkService.wifiNetworks || [];
                        if (pendingWifiSsid.length === 0) {
                            return list;
                        }
                        const out = [];
                        for (let i = 0; i < list.length; ++i) {
                            if (list[i] && list[i].ssid !== pendingWifiSsid) {
                                out.push(list[i]);
                            }
                        }
                        return out;
                    }

                    function wifiIconForSignal(signal) {
                        if (signal >= 66) {
                            return "wifi";
                        }
                        if (signal >= 33) {
                            return "wifi-high";
                        }
                        return "wifi-low";
                    }

                    function clearPendingPassword() {
                        if (pendingWifiSsid.length > 0) {
                            pendingWifiSsid = "";
                            wifiPasswordField.text = "";
                            return true;
                        }
                        return false;
                    }

                    BentoCard {
                        id: wifiTopCard
                        spacing: Theme.space1

                        Item {
                            width: parent.width
                            height: 24

                            Rectangle {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                height: 24
                                implicitWidth: wifiBackRow.implicitWidth + 10
                                radius: Theme.bentoRowRadius
                                color: "transparent"

                                StateOverlay {
                                    hovered: wifiBackMouse.containsMouse
                                    pressed: wifiBackMouse.pressed
                                }

                                Row {
                                    id: wifiBackRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: "chevron-left"
                                        size: 14
                                        color: Theme.textPrimary
                                    }

                                    UiText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        role: "title"
                                        text: Strings.networkTitle
                                        color: Theme.textPrimary
                                    }
                                }

                                MouseArea {
                                    id: wifiBackMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ControlCenterService.closeSubView()
                                }
                            }
                        }

                        Rectangle {
                            visible: NetworkService.available && NetworkService.connectionType !== "none"
                            width: parent.width
                            height: 34
                            radius: Theme.bentoRowRadius
                            color: "transparent"

                            StateOverlay {
                                hovered: activeNetMouse.containsMouse
                                pressed: activeNetMouse.pressed
                            }

                            Rectangle {
                                id: activeNetBadge
                                anchors.left: parent.left
                                anchors.leftMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                width: 24
                                height: 24
                                radius: Theme.bentoRowRadius
                                color: Theme.accentSubtle
                                border.width: Theme.borderWidth
                                border.color: Theme.accentBorder

                                Icon {
                                    anchors.centerIn: parent
                                    name: NetworkService.connectionType === "ethernet" ? "network" : "wifi"
                                    size: 14
                                    color: Theme.accent
                                }
                            }

                            Column {
                                anchors.left: activeNetBadge.right
                                anchors.leftMargin: Theme.space2
                                anchors.right: netDiscPill.visible ? netDiscPill.left : parent.right
                                anchors.rightMargin: Theme.space2
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 0

                                UiText {
                                    width: parent.width
                                    role: "body"
                                    font.weight: Font.DemiBold
                                    text: NetworkService.activeName
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                UiText {
                                    width: parent.width
                                    role: "micro"
                                    text: {
                                        const kind = NetworkService.connectionType === "ethernet"
                                            ? Strings.networkEthernet
                                            : Strings.networkWifi;
                                        return NetworkService.activeDevice.length > 0
                                            ? (kind + " · " + NetworkService.activeDevice)
                                            : kind;
                                    }
                                    color: Theme.textMuted
                                    elide: Text.ElideRight
                                }
                            }

                            Rectangle {
                                id: netDiscPill
                                visible: activeNetMouse.containsMouse
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                height: 20
                                implicitWidth: netDiscLabel.implicitWidth + 12
                                radius: 5
                                color: "transparent"
                                border.width: 0

                                UiText {
                                    id: netDiscLabel
                                    anchors.centerIn: parent
                                    role: "micro"
                                    font.weight: Font.DemiBold
                                    text: Strings.networkDisconnect
                                    color: Theme.danger
                                }
                            }

                            MouseArea {
                                id: activeNetMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !NetworkService.busy
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: NetworkService.disconnectActive()
                            }
                        }

                        UiText {
                            visible: !NetworkService.available
                            width: parent.width
                            leftPadding: 4
                            role: "caption"
                            text: Strings.networkUnavailable
                            color: Theme.textMuted
                        }

                        UiText {
                            visible: NetworkService.available && NetworkService.connectionType === "none"
                            width: parent.width
                            leftPadding: 4
                            role: "caption"
                            text: NetworkService.wifiEnabled ? Strings.networkDisconnected : Strings.networkWifiDisabled
                            color: NetworkService.wifiEnabled ? Theme.warning : Theme.textMuted
                        }

                        UiText {
                            visible: NetworkService.errorMessage.length > 0
                            width: parent.width
                            leftPadding: 4
                            role: "caption"
                            text: NetworkService.errorMessage
                            color: Theme.danger
                            wrapMode: Text.WordWrap
                        }
                    }

                    BentoCard {
                        visible: NetworkService.available
                        spacing: 4
                        clip: true

                        Item {
                            width: parent.width
                            height: 22

                            UiText {
                                anchors.left: parent.left
                                anchors.leftMargin: 4
                                anchors.right: wifiHeaderControls.left
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                role: "caption"
                                font.weight: Font.DemiBold
                                text: !NetworkService.wifiEnabled
                                    ? Strings.networkWifiDisabled
                                    : Strings.networkWifiListHeader
                                color: NetworkService.wifiEnabled ? Theme.textSecondary : Theme.textMuted
                                elide: Text.ElideRight
                            }

                            Row {
                                id: wifiHeaderControls
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Rectangle {
                                    visible: NetworkService.wifiEnabled
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 22
                                    height: 22
                                    radius: Theme.bentoRowRadius
                                    color: NetworkService.scanning ? Theme.accentSubtle : "transparent"

                                    StateOverlay {
                                        hovered: wifiScanMouse.containsMouse
                                        pressed: wifiScanMouse.pressed
                                        activeSurface: NetworkService.scanning
                                    }

                                    Icon {
                                        id: wifiRefreshIcon
                                        anchors.centerIn: parent
                                        name: "refresh-cw"
                                        size: 14
                                        color: NetworkService.scanning ? Theme.accent : Theme.textSecondary

                                        RotationAnimation on rotation {
                                            from: 0
                                            to: 360
                                            duration: 900
                                            loops: Animation.Infinite
                                            running: NetworkService.scanning && Theme.motionEnabled
                                            onRunningChanged: {
                                                if (!running) {
                                                    wifiRefreshIcon.rotation = 0;
                                                }
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: wifiScanMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: !NetworkService.scanning && !NetworkService.busy
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: NetworkService.scanWifi(true)
                                    }
                                }

                                ToggleSwitch {
                                    anchors.verticalCenter: parent.verticalCenter
                                    compact: true
                                    checked: NetworkService.wifiEnabled
                                    enabled: !NetworkService.busy
                                    onToggled: NetworkService.toggleWifi()
                                }
                            }
                        }

                        Item {
                            visible: wifiSubRoot.pendingWifiSsid.length > 0
                            width: parent.width
                            height: visible ? (pwdBox.implicitHeight + 6) : 0

                            Rectangle {
                                id: pwdBox
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                implicitHeight: pwdCol.implicitHeight + (Theme.space2 * 2)
                                radius: Theme.radiusControl
                                color: Theme.surfaceSecondary

                                Column {
                                    id: pwdCol
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: Theme.space2
                                    spacing: 6

                                    UiText {
                                        width: parent.width
                                        leftPadding: 2
                                        role: "body"
                                        font.weight: Font.DemiBold
                                        text: wifiSubRoot.pendingWifiSsid
                                        color: Theme.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    TextField {
                                        id: wifiPasswordField
                                        width: parent.width
                                        password: true
                                        placeholder: Strings.networkPasswordPlaceholder
                                        onAccepted: {
                                            const ssid = wifiSubRoot.pendingWifiSsid;
                                            const pwd = wifiPasswordField.text;
                                            wifiSubRoot.pendingWifiSsid = "";
                                            wifiPasswordField.text = "";
                                            overlayWindow.focusRootKeys();
                                            NetworkService.connectWifi(ssid, pwd);
                                        }
                                        onEscaped: {
                                            wifiSubRoot.pendingWifiSsid = "";
                                            wifiPasswordField.text = "";
                                            overlayWindow.focusRootKeys();
                                        }
                                    }

                                    Row {
                                        anchors.right: parent.right
                                        spacing: Theme.space1

                                        ActionButton {
                                            size: "small"
                                            text: Strings.sessionCancel
                                            onClicked: {
                                                wifiSubRoot.pendingWifiSsid = "";
                                                wifiPasswordField.text = "";
                                                overlayWindow.focusRootKeys();
                                            }
                                        }

                                        ActionButton {
                                            size: "small"
                                            variant: "primary"
                                            text: Strings.networkConnect
                                            enabled: wifiPasswordField.text.length > 0
                                            onClicked: {
                                                const ssid = wifiSubRoot.pendingWifiSsid;
                                                const pwd = wifiPasswordField.text;
                                                wifiSubRoot.pendingWifiSsid = "";
                                                wifiPasswordField.text = "";
                                                overlayWindow.focusRootKeys();
                                                NetworkService.connectWifi(ssid, pwd);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        UiText {
                            visible: NetworkService.wifiEnabled && wifiSubRoot.visibleWifiNetworks.length === 0
                            width: parent.width
                            leftPadding: 4
                            topPadding: 4
                            bottomPadding: 4
                            role: "caption"
                            text: NetworkService.scanning ? Strings.networkScanning : Strings.networkNoWifi
                            color: Theme.textMuted
                        }

                        ListView {
                            id: wifiListView
                            readonly property bool scrollable: contentHeight > height + 2
                            visible: NetworkService.wifiEnabled && wifiSubRoot.visibleWifiNetworks.length > 0
                            width: parent.width
                            height: Math.min(220, Math.max(30, contentHeight))
                            clip: true
                            spacing: 2
                            bottomMargin: 2
                            boundsBehavior: Flickable.StopAtBounds
                            model: wifiSubRoot.visibleWifiNetworks

                            ScrollBar.vertical: ScrollBar {
                                policy: wifiListView.scrollable ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                                width: 6
                                background: Item {}
                                contentItem: Rectangle {
                                    implicitWidth: 4
                                    radius: 2
                                    color: Theme.textMuted
                                    opacity: 0.42
                                }
                            }

                            delegate: Rectangle {
                                id: wifiRow
                                required property var modelData
                                readonly property bool isHovered: wifiRowMouse.containsMouse || wifiForgetMouse.containsMouse

                                width: wifiListView.width - (wifiListView.scrollable ? 8 : 0)
                                height: 30
                                radius: Theme.bentoRowRadius
                                color: "transparent"

                                StateOverlay {
                                    hovered: wifiRow.isHovered
                                    pressed: wifiRowMouse.pressed
                                }

                                Icon {
                                    id: wSigIcon
                                    anchors.left: parent.left
                                    anchors.leftMargin: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: wifiSubRoot.wifiIconForSignal(wifiRow.modelData.signal)
                                    size: 14
                                    color: wifiRow.modelData.active ? Theme.textPrimary : Theme.textSecondary
                                }

                                UiText {
                                    anchors.left: wSigIcon.right
                                    anchors.leftMargin: 8
                                    anchors.right: wRightSlot.left
                                    anchors.rightMargin: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "body"
                                    font.weight: wifiRow.modelData.active ? Font.DemiBold : Font.Medium
                                    text: wifiRow.modelData.ssid
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                Row {
                                    id: wRightSlot
                                    anchors.right: parent.right
                                    anchors.rightMargin: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4

                                    UiText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        role: "micro"
                                        tabular: true
                                        text: wifiRow.modelData.signal + "%"
                                        color: Theme.textMuted
                                    }

                                    Rectangle {
                                        visible: wifiRow.modelData.saved && wifiRow.isHovered
                                        width: 20
                                        height: 20
                                        radius: 5
                                        color: wifiForgetMouse.containsMouse ? Theme.dangerSubtle : "transparent"

                                        Icon {
                                            anchors.centerIn: parent
                                            name: "trash-2"
                                            size: 12
                                            color: wifiForgetMouse.containsMouse ? Theme.danger : Theme.textMuted
                                        }

                                        MouseArea {
                                            id: wifiForgetMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: NetworkService.forgetNetwork(wifiRow.modelData.ssid)
                                        }
                                    }
                                }

                                MouseArea {
                                    id: wifiRowMouse
                                    anchors.fill: parent
                                    anchors.rightMargin: (wifiRow.modelData.saved && wifiRow.isHovered) ? 28 : 0
                                    hoverEnabled: true
                                    enabled: !NetworkService.busy
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        if (wifiRow.modelData.active) {
                                            return;
                                        }
                                        if (wifiRow.modelData.secured && !wifiRow.modelData.saved) {
                                            wifiSubRoot.pendingWifiSsid = wifiRow.modelData.ssid;
                                            wifiPasswordField.text = "";
                                            wifiPasswordField.focusInput();
                                        } else {
                                            NetworkService.connectWifi(wifiRow.modelData.ssid, "");
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ================================================================
            // LAZY COMPONENT: BLUETOOTH SUB-VIEW
            // ================================================================
            Component {
                id: btSubComponent

                Column {
                    id: btSubRoot
                    width: parent ? parent.width : 0
                    spacing: Theme.bentoSpacing

                    property bool showUnnamedBt: false

                    readonly property var visibleBtDevices: showUnnamedBt
                        ? BluetoothService.namedDevices.concat(BluetoothService.anonymousDevices)
                        : BluetoothService.namedDevices

                    BentoCard {
                        id: wifiTopCard
                        spacing: Theme.space1

                        Item {
                            width: parent.width
                            height: 24

                            Rectangle {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                height: 24
                                implicitWidth: btBackRow.implicitWidth + 10
                                radius: Theme.bentoRowRadius
                                color: "transparent"

                                StateOverlay {
                                    hovered: btBackMouse.containsMouse
                                    pressed: btBackMouse.pressed
                                }

                                Row {
                                    id: btBackRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: "chevron-left"
                                        size: 14
                                        color: Theme.textPrimary
                                    }

                                    UiText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        role: "title"
                                        text: Strings.bluetoothTitle
                                        color: Theme.textPrimary
                                    }
                                }

                                MouseArea {
                                    id: btBackMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ControlCenterService.closeSubView()
                                }
                            }

                            Row {
                                visible: BluetoothService.available
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Rectangle {
                                    visible: BluetoothService.powered
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 22
                                    height: 22
                                    radius: Theme.bentoRowRadius
                                    color: BluetoothService.scanning ? Theme.accentSubtle : "transparent"

                                    StateOverlay {
                                        hovered: btScanMouse.containsMouse
                                        pressed: btScanMouse.pressed
                                        activeSurface: BluetoothService.scanning
                                    }

                                    Icon {
                                        id: btRefreshIcon
                                        anchors.centerIn: parent
                                        name: "refresh-cw"
                                        size: 14
                                        color: BluetoothService.scanning ? Theme.accent : Theme.textSecondary

                                        RotationAnimation on rotation {
                                            from: 0
                                            to: 360
                                            duration: 900
                                            loops: Animation.Infinite
                                            running: BluetoothService.scanning && Theme.motionEnabled
                                            onRunningChanged: {
                                                if (!running) {
                                                    btRefreshIcon.rotation = 0;
                                                }
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: btScanMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: !BluetoothService.busy
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            if (BluetoothService.scanning) {
                                                BluetoothService.stopScan();
                                            } else {
                                                BluetoothService.startScan();
                                            }
                                        }
                                    }
                                }

                                ToggleSwitch {
                                    anchors.verticalCenter: parent.verticalCenter
                                    compact: true
                                    checked: BluetoothService.powered
                                    enabled: !BluetoothService.busy
                                    onToggled: BluetoothService.togglePower()
                                }
                            }
                        }

                        UiText {
                            visible: !BluetoothService.available
                            width: parent.width
                            leftPadding: 4
                            role: "caption"
                            text: Strings.bluetoothUnavailable
                            color: Theme.textMuted
                        }

                        UiText {
                            visible: BluetoothService.available && !BluetoothService.powered
                            width: parent.width
                            leftPadding: 4
                            role: "caption"
                            text: Strings.bluetoothDisabled
                            color: Theme.textMuted
                        }

                        Rectangle {
                            readonly property var dev: BluetoothService.connectedDevice
                            visible: BluetoothService.available && BluetoothService.powered && Boolean(dev)
                            width: parent.width
                            height: 34
                            radius: Theme.bentoRowRadius
                            color: "transparent"

                            StateOverlay {
                                hovered: connBtMouse.containsMouse
                                pressed: connBtMouse.pressed
                            }

                            Rectangle {
                                id: btConnBadge
                                anchors.left: parent.left
                                anchors.leftMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                width: 24
                                height: 24
                                radius: Theme.bentoRowRadius
                                color: Theme.accentSubtle
                                border.width: Theme.borderWidth
                                border.color: Theme.accentBorder

                                Icon {
                                    anchors.centerIn: parent
                                    name: "bluetooth-connected"
                                    size: 14
                                    color: Theme.accent
                                }
                            }

                            Column {
                                anchors.left: btConnBadge.right
                                anchors.leftMargin: Theme.space2
                                anchors.right: btConnRight.left
                                anchors.rightMargin: Theme.space2
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 0

                                UiText {
                                    width: parent.width
                                    role: "body"
                                    font.weight: Font.DemiBold
                                    text: parent.parent.dev ? parent.parent.dev.name : ""
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                UiText {
                                    width: parent.width
                                    role: "micro"
                                    text: Strings.bluetoothConnected
                                    color: Theme.textMuted
                                }
                            }

                            Item {
                                id: btConnRight
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                height: 20
                                width: btDiscPill.visible
                                    ? btDiscPill.implicitWidth
                                    : (btBatChip.visible ? btBatChip.implicitWidth : 0)

                                Rectangle {
                                    id: btBatChip
                                    visible: !connBtMouse.containsMouse && Boolean(parent.parent.dev) && parent.parent.dev.battery >= 0
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 20
                                    implicitWidth: btBatLabel.implicitWidth + 10
                                    radius: 5
                                    color: Theme.surfaceSecondary

                                    UiText {
                                        id: btBatLabel
                                        anchors.centerIn: parent
                                        role: "micro"
                                        tabular: true
                                        font.weight: Font.DemiBold
                                        text: (parent.parent.parent.dev && parent.parent.parent.dev.battery >= 0)
                                            ? (parent.parent.parent.dev.battery + "%")
                                            : ""
                                        color: Theme.textSecondary
                                    }
                                }

                                Rectangle {
                                    id: btDiscPill
                                    visible: connBtMouse.containsMouse
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 20
                                    implicitWidth: btDiscLabel.implicitWidth + 12
                                    radius: 5
                                    color: "transparent"
                                    border.width: 0

                                    UiText {
                                        id: btDiscLabel
                                        anchors.centerIn: parent
                                        role: "micro"
                                        font.weight: Font.DemiBold
                                        text: Strings.bluetoothDisconnect
                                        color: Theme.danger
                                    }
                                }
                            }

                            MouseArea {
                                id: connBtMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !BluetoothService.busy && Boolean(parent.dev)
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    if (parent.dev) {
                                        BluetoothService.disconnectDevice(parent.dev.mac);
                                    }
                                }
                            }
                        }
                    }

                    BentoCard {
                        visible: BluetoothService.available && BluetoothService.powered
                        spacing: 2
                        clip: true

                        Item {
                            width: parent.width
                            height: 18

                            UiText {
                                anchors.left: parent.left
                                anchors.leftMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                role: "micro"
                                text: Strings.bluetoothDevicesHeader
                                color: Theme.textMuted
                            }

                            UiText {
                                visible: BluetoothService.anonymousCount > 0
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                role: "micro"
                                text: btSubRoot.showUnnamedBt
                                    ? Strings.bluetoothHideUnnamed
                                    : (Strings.bluetoothShowUnnamed + " (" + BluetoothService.anonymousCount + ")")
                                color: unnamedMouse.containsMouse ? Theme.textPrimary : Theme.textMuted

                                MouseArea {
                                    id: unnamedMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: btSubRoot.showUnnamedBt = !btSubRoot.showUnnamedBt
                                }
                            }
                        }

                        UiText {
                            visible: btSubRoot.visibleBtDevices.length === 0
                            width: parent.width
                            leftPadding: 4
                            topPadding: 4
                            bottomPadding: 4
                            role: "caption"
                            text: BluetoothService.scanning ? Strings.bluetoothScanning : Strings.bluetoothEmpty
                            color: Theme.textMuted
                        }

                        ListView {
                            id: btListView
                            readonly property bool scrollable: contentHeight > height + 2
                            visible: btSubRoot.visibleBtDevices.length > 0
                            width: parent.width
                            height: Math.min(220, Math.max(30, contentHeight))
                            clip: true
                            spacing: 2
                            bottomMargin: 2
                            boundsBehavior: Flickable.StopAtBounds
                            model: btSubRoot.visibleBtDevices

                            ScrollBar.vertical: ScrollBar {
                                policy: btListView.scrollable ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                                width: 6
                                background: Item {}
                                contentItem: Rectangle {
                                    implicitWidth: 4
                                    radius: 2
                                    color: Theme.textMuted
                                    opacity: 0.42
                                }
                            }

                            delegate: Rectangle {
                                id: btRow
                                required property var modelData
                                readonly property bool isHovered: btRowMouse.containsMouse || btForgetMouse.containsMouse

                                width: btListView.width - (btListView.scrollable ? 8 : 0)
                                height: 30
                                radius: Theme.bentoRowRadius
                                color: "transparent"

                                StateOverlay {
                                    hovered: btRow.isHovered
                                    pressed: btRowMouse.pressed
                                }

                                Icon {
                                    id: btDevIcon
                                    anchors.left: parent.left
                                    anchors.leftMargin: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "bluetooth"
                                    size: 14
                                    color: btRow.modelData.paired ? Theme.textPrimary : Theme.textSecondary
                                }

                                UiText {
                                    anchors.left: btDevIcon.right
                                    anchors.leftMargin: 8
                                    anchors.right: btRowRight.left
                                    anchors.rightMargin: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "body"
                                    font.weight: btRow.modelData.paired ? Font.Medium : Font.Normal
                                    text: btRow.modelData.name
                                    color: btRow.modelData.anonymous ? Theme.textMuted : Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                Row {
                                    id: btRowRight
                                    anchors.right: parent.right
                                    anchors.rightMargin: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4

                                    UiText {
                                        visible: btRow.modelData.paired && !btRow.isHovered
                                        anchors.verticalCenter: parent.verticalCenter
                                        role: "micro"
                                        text: Strings.bluetoothPaired
                                        color: Theme.textMuted
                                    }

                                    Rectangle {
                                        visible: btRow.modelData.paired && btRow.isHovered
                                        width: 20
                                        height: 20
                                        radius: 5
                                        color: btForgetMouse.containsMouse ? Theme.dangerSubtle : "transparent"

                                        Icon {
                                            anchors.centerIn: parent
                                            name: "trash-2"
                                            size: 12
                                            color: btForgetMouse.containsMouse ? Theme.danger : Theme.textMuted
                                        }

                                        MouseArea {
                                            id: btForgetMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: BluetoothService.forgetDevice(btRow.modelData.mac)
                                        }
                                    }
                                }

                                MouseArea {
                                    id: btRowMouse
                                    anchors.fill: parent
                                    anchors.rightMargin: (btRow.modelData.paired && btRow.isHovered) ? 28 : 0
                                    hoverEnabled: true
                                    enabled: !BluetoothService.busy
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: BluetoothService.connectDevice(btRow.modelData.mac)
                                }
                            }
                        }
                    }
                }
            }

            // ================================================================
            // LAZY COMPONENT: AUDIO OUTPUT & PER-APP MIXER SUB-VIEW
            // ================================================================
            Component {
                id: audioSubComponent

                Column {
                    id: audioSubRoot
                    width: parent ? parent.width : 0
                    spacing: Theme.bentoSpacing

                    Component.onCompleted: AudioService.acquireMixerWatch()
                    Component.onDestruction: AudioService.releaseMixerWatch()

                    // Header card: Back + Sound title + Open full Sound Settings button
                    BentoCard {
                        pad: Theme.bentoCardCompactPadding
                        spacing: 0

                        Item {
                            width: parent.width
                            height: 28

                            Rectangle {
                                id: audioBackBtn
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 26
                                height: 26
                                radius: Theme.bentoRowRadius
                                color: "transparent"

                                StateOverlay {
                                    hovered: audioBackMouse.containsMouse
                                    pressed: audioBackMouse.pressed
                                }

                                Icon {
                                    anchors.centerIn: parent
                                    name: "arrow-left"
                                    size: 14
                                    color: Theme.textPrimary
                                }

                                MouseArea {
                                    id: audioBackMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ControlCenterService.closeSubView()
                                }
                            }

                            UiText {
                                anchors.left: audioBackBtn.right
                                anchors.leftMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                role: "title"
                                font.weight: Font.DemiBold
                                text: Strings.settingsTabSound
                                color: Theme.textPrimary
                            }

                            Rectangle {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: 26
                                height: 26
                                radius: Theme.bentoRowRadius
                                color: "transparent"

                                StateOverlay {
                                    hovered: audioSetMouse.containsMouse
                                    pressed: audioSetMouse.pressed
                                }

                                Icon {
                                    anchors.centerIn: parent
                                    name: "settings"
                                    size: 13
                                    color: audioSetMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                                }

                                MouseArea {
                                    id: audioSetMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ControlCenterService.openSettings("sound")
                                }
                            }
                        }
                    }

                    // Scrollable Output Devices + Per-App Mixer
                    Flickable {
                        id: audioSubFlick
                        width: parent.width
                        height: Math.min(390, audioSubCol.implicitHeight)
                        contentWidth: width
                        contentHeight: audioSubCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: audioSubCol
                            width: parent.width
                            spacing: Theme.bentoSpacing

                            // Output devices card
                            BentoCard {
                                pad: 8
                                spacing: 4

                                UiText {
                                    role: "micro"
                                    font.weight: Font.DemiBold
                                    text: Strings.settingsSectionOutputAudio.toUpperCase()
                                    color: Theme.textMuted
                                }

                                Repeater {
                                    model: AudioService.outputSinks

                                    delegate: Rectangle {
                                        id: ccSinkRow
                                        required property var modelData
                                        readonly property bool isDefault: Boolean(modelData && modelData.isDefault)

                                        width: parent.width
                                        height: 32
                                        radius: Theme.bentoRowRadius
                                        color: isDefault ? Theme.accentSubtle : Theme.surfaceSecondary
                                        border.width: Theme.borderWidth
                                        border.color: isDefault ? Theme.accentBorder : Theme.railModuleBorder

                                        StateOverlay {
                                            hovered: !ccSinkRow.isDefault && ccSinkMouse.containsMouse
                                            pressed: ccSinkMouse.pressed
                                        }

                                        Row {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 8
                                            anchors.right: parent.right
                                            anchors.rightMargin: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 7

                                            Icon {
                                                anchors.verticalCenter: parent.verticalCenter
                                                name: ccSinkRow.modelData && ccSinkRow.modelData.isBluetooth ? "bluetooth-connected" : "volume-2"
                                                size: 13
                                                color: ccSinkRow.isDefault ? Theme.accent : Theme.textSecondary
                                            }

                                            UiText {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width - 20
                                                role: "caption"
                                                font.weight: ccSinkRow.isDefault ? Font.DemiBold : Font.Medium
                                                text: ccSinkRow.modelData ? ccSinkRow.modelData.description : ""
                                                color: Theme.textPrimary
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: ccSinkMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: ccSinkRow.isDefault ? Qt.ArrowCursor : Qt.PointingHandCursor
                                            onClicked: {
                                                if (!ccSinkRow.isDefault && ccSinkRow.modelData && ccSinkRow.modelData.name) {
                                                    AudioService.setDefaultSink(ccSinkRow.modelData.name);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // Per-application mixer card
                            BentoCard {
                                pad: 8
                                spacing: 6

                                UiText {
                                    role: "micro"
                                    font.weight: Font.DemiBold
                                    text: Strings.settingsSectionAppMixer.toUpperCase()
                                    color: Theme.textMuted
                                }

                                UiText {
                                    visible: AudioService.appStreams.length === 0
                                    role: "caption"
                                    text: Strings.settingsAudioNoApps
                                    color: Theme.textMuted
                                    wrapMode: Text.WordWrap
                                    width: parent.width
                                }

                                Repeater {
                                    model: AudioService.appStreams

                                    delegate: Column {
                                        id: ccAppCol
                                        required property var modelData
                                        required property int index

                                        property int draftVol: modelData ? (modelData.volumePercent || 0) : 0
                                        property bool draggingVol: false

                                        onModelDataChanged: {
                                            if (!draggingVol && modelData) {
                                                draftVol = modelData.volumePercent || 0;
                                            }
                                        }

                                        width: parent.width
                                        spacing: 4

                                        Rectangle {
                                            visible: ccAppCol.index > 0
                                            width: parent.width
                                            height: Theme.borderWidth
                                            color: Theme.railModuleBorder
                                        }

                                        // App icon + name + mute toggle + percentage
                                        Item {
                                            width: parent.width
                                            height: 22

                                            Item {
                                                id: ccAppIcoSlot
                                                anchors.left: parent.left
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 16
                                                height: 16

                                                readonly property string resolvedIcon: (ccAppCol.modelData && ccAppCol.modelData.iconName)
                                                    ? Quickshell.iconPath(ccAppCol.modelData.iconName, true)
                                                    : ""

                                                Image {
                                                    id: ccAppImg
                                                    anchors.fill: parent
                                                    visible: ccAppIcoSlot.resolvedIcon.length > 0 && status === Image.Ready
                                                    source: ccAppIcoSlot.resolvedIcon
                                                    sourceSize: Qt.size(
                                                        Math.round(16 * (Screen.devicePixelRatio || 1)),
                                                        Math.round(16 * (Screen.devicePixelRatio || 1))
                                                    )
                                                    fillMode: Image.PreserveAspectFit
                                                    smooth: true
                                                    mipmap: true
                                                }

                                                Icon {
                                                    anchors.centerIn: parent
                                                    visible: !ccAppImg.visible
                                                    name: "volume-2"
                                                    size: 13
                                                    color: Theme.textSecondary
                                                }
                                            }

                                            UiText {
                                                anchors.left: ccAppIcoSlot.right
                                                anchors.leftMargin: 6
                                                anchors.right: ccAppHeaderRight.left
                                                anchors.rightMargin: 6
                                                anchors.verticalCenter: parent.verticalCenter
                                                role: "caption"
                                                font.weight: Font.DemiBold
                                                text: ccAppCol.modelData ? ccAppCol.modelData.name : ""
                                                color: Theme.textPrimary
                                                elide: Text.ElideRight
                                            }

                                            Row {
                                                id: ccAppHeaderRight
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 6

                                                Rectangle {
                                                    readonly property bool isMuted: Boolean(ccAppCol.modelData && ccAppCol.modelData.muted)
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: 20
                                                    height: 20
                                                    radius: 5
                                                    color: isMuted ? Theme.dangerSubtle : "transparent"
                                                    border.width: isMuted ? Theme.borderWidth : 0
                                                    border.color: Theme.dangerBorder

                                                    StateOverlay {
                                                        hovered: ccAppMuteM.containsMouse
                                                        pressed: ccAppMuteM.pressed
                                                    }

                                                    Icon {
                                                        anchors.centerIn: parent
                                                        name: parent.isMuted ? "volume-x" : "volume-2"
                                                        size: 12
                                                        color: parent.isMuted ? Theme.danger : (ccAppMuteM.containsMouse ? Theme.textPrimary : Theme.textMuted)
                                                    }

                                                    MouseArea {
                                                        id: ccAppMuteM
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (ccAppCol.modelData) {
                                                                AudioService.setAppMute(ccAppCol.modelData.id, !ccAppCol.modelData.muted);
                                                            }
                                                        }
                                                    }
                                                }

                                                UiText {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: 32
                                                    horizontalAlignment: Text.AlignRight
                                                    role: "micro"
                                                    tabular: true
                                                    font.weight: Font.DemiBold
                                                    text: ccAppCol.draftVol + "%"
                                                    color: (ccAppCol.modelData && ccAppCol.modelData.muted) ? Theme.textMuted : Theme.textSecondary
                                                }
                                            }
                                        }

                                        // Full-width sleek Coral volume slider
                                        Item {
                                            id: ccAppTrack
                                            width: parent.width
                                            height: 18

                                            readonly property real ratio: Math.max(0, Math.min(1, ccAppCol.draftVol / 100.0))
                                            readonly property bool isMuted: Boolean(ccAppCol.modelData && ccAppCol.modelData.muted)

                                            Rectangle {
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                height: 4
                                                radius: 2
                                                color: Theme.surfaceTrack

                                                Rectangle {
                                                    width: Math.round(parent.width * ccAppTrack.ratio)
                                                    height: parent.height
                                                    radius: 2
                                                    color: ccAppTrack.isMuted ? Theme.textMuted : Theme.accent
                                                }
                                            }

                                            Rectangle {
                                                width: 10
                                                height: 10
                                                radius: 5
                                                anchors.verticalCenter: parent.verticalCenter
                                                x: Math.max(0, Math.min(parent.width - width, Math.round(parent.width * ccAppTrack.ratio) - 5))
                                                color: ccAppTrack.isMuted ? Theme.textMuted : Theme.accent
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                function updateFromX(mx) {
                                                    const r = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                                                    ccAppCol.draftVol = Math.round(r * 100);
                                                }
                                                onPressed: function(mouse) {
                                                    ccAppCol.draggingVol = true;
                                                    updateFromX(mouse.x);
                                                }
                                                onPositionChanged: function(mouse) {
                                                    if (pressed) updateFromX(mouse.x);
                                                }
                                                onReleased: {
                                                    ccAppCol.draggingVol = false;
                                                    if (ccAppCol.modelData) {
                                                        AudioService.setAppVolume(ccAppCol.modelData.id, ccAppCol.draftVol);
                                                    }
                                                }
                                            }
                                        }

                                        // Compact output routing chips with clean short labels
                                        Flow {
                                            visible: AudioService.outputSinks.length > 1
                                            width: parent.width
                                            spacing: 4

                                            Repeater {
                                                model: AudioService.outputSinks

                                                delegate: Rectangle {
                                                    id: ccRouteChip
                                                    required property var modelData
                                                    readonly property bool active: Boolean(
                                                        ccAppCol.modelData && ccRouteChip.modelData
                                                        && ccAppCol.modelData.sinkName === ccRouteChip.modelData.name
                                                    )

                                                    height: 20
                                                    implicitWidth: Math.min(126, ccRouteTxt.implicitWidth + 12)
                                                    radius: 4
                                                    color: active ? Theme.accentSubtle : Theme.surfaceSecondary
                                                    border.width: Theme.borderWidth
                                                    border.color: active ? Theme.accentBorder : Theme.railModuleBorder

                                                    UiText {
                                                        id: ccRouteTxt
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        anchors.leftMargin: 6
                                                        anchors.rightMargin: 6
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        role: "micro"
                                                        font.weight: ccRouteChip.active ? Font.DemiBold : Font.Normal
                                                        text: ccRouteChip.modelData ? (ccRouteChip.modelData.shortLabel || ccRouteChip.modelData.description) : ""
                                                        color: ccRouteChip.active ? Theme.accent : Theme.textSecondary
                                                        elide: Text.ElideRight
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: ccRouteChip.active ? Qt.ArrowCursor : Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (!ccRouteChip.active && ccAppCol.modelData && ccRouteChip.modelData) {
                                                                AudioService.moveAppToSink(ccAppCol.modelData.id, ccRouteChip.modelData.name);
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
                    }
                }
            }
        }
    }
}
