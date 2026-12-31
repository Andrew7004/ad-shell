import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../i18n"
import "../../services"
import "../ui"

// Lazy centered Notification History popover (Elevated Ceramic Bento, 0 RAM/CPU when closed).
Loader {
    id: notifPopoverLoader

    readonly property bool isOpen: ControlCenterService.activePopover === "notifications"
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
        onTriggered: notifPopoverLoader.focusReady = notifPopoverLoader.isOpen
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
    sourceComponent: notifPopoverComponent

    onIsOpenChanged: {
        if (isOpen) {
            _syncShown();
        }
        if (isOpen) {
            closing = false;
            NotificationService.markAllRead();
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
        id: notifPopoverComponent

        PanelWindow {
            id: popWindow
            screen: ControlCenterService.popoverScreen

            // No input while closed: the window stays mapped (see warmed)
            mask: Region {
                item: (notifPopoverLoader.isOpen || notifPopoverLoader.closing) ? popWindow.contentItem : null
            }

            function playEnter() {
                exitAnim.stop();
                popCol.opacity = Theme.motionEnabled ? 0.0 : 1.0;
                popShell.contentAnimY = Theme.motionEnabled ? -4 : 0;
                enterGate.arm();
                keyTrap.forceActiveFocus();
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

            Component.onCompleted: {
                NotificationService.markAllRead();
                playEnter();
            }

            // Centered under the bar button that opened it (screen center when opened another way)
            readonly property real _screenW: screen ? screen.width : 1920
            anchors {
                top: true
                left: true
            }
            margins {
                top: Theme.popoverTopOffset - 8
                // Centered on the screen, under the bar's center island (not under the bell)
                left: Math.round((_screenW - implicitWidth) / 2)
            }

            implicitWidth: 340
            implicitHeight: popShell.height + 16
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "kj-popover"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: notifPopoverLoader.focusReady
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None

            Item {
                id: keyTrap
                focus: true
                Keys.onEscapePressed: function(event) {
                    ControlCenterService.hide();
                    event.accepted = true;
                }
            }

            SurfaceCard {
                id: popShell
                bento: true
                x: 0
                y: 8
                width: parent.width
                height: Math.min(440, popCol.implicitHeight + (Theme.bentoPadding * 2))

                property real animY: Theme.motionEnabled ? -8 : 0
                property real contentAnimY: Theme.motionEnabled ? -4 : 0
                transform: Translate { y: popShell.animY }
                opacity: Theme.motionEnabled ? Theme.animBlurOpacityFloor : 1.0

                // Uniform Two-Phase Peel: no clip wrapper (intact 16px corners), no scale (zero NativeRendering jitter)
                ParallelAnimation {
                    id: enterAnim
                    NumberAnimation {
                        target: popShell; property: "animY"
                        from: Theme.motionEnabled ? -8 : 0; to: 0
                        duration: Theme.animPopoverIn
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: popShell; property: "opacity"
                        from: Theme.motionEnabled ? Theme.animBlurOpacityFloor : 1.0; to: 1.0
                        duration: Theme.animOpacityIn
                        easing.type: Easing.OutCubic
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: Theme.motionLevel === "spring" ? 25 : 0 }
                        ParallelAnimation {
                            NumberAnimation {
                                target: popCol; property: "opacity"
                                from: Theme.motionEnabled ? 0.0 : 1.0; to: 1.0
                                duration: Theme.motionEnabled ? Math.round(130 * Theme.motionScale) : 0
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                target: popShell; property: "contentAnimY"
                                from: Theme.motionEnabled ? -4 : 0; to: 0
                                duration: Theme.motionEnabled ? Math.round(140 * Theme.motionScale) : 0
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                ParallelAnimation {
                    id: exitAnim
                    onFinished: notifPopoverLoader.closing = false
                    NumberAnimation {
                        target: popCol; property: "opacity"
                        to: 0.0; duration: Theme.motionEnabled ? Math.round(65 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: popShell; property: "contentAnimY"
                        to: -4; duration: Theme.motionEnabled ? Math.round(65 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: popShell; property: "animY"
                        to: -6; duration: Theme.motionEnabled ? Math.round(105 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: popShell; property: "opacity"
                        to: 0.0; duration: Theme.motionEnabled ? Math.round(105 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                }

                Column {
                    id: popCol
                    opacity: Theme.motionEnabled ? 0.0 : 1.0
                    transform: Translate { y: popShell.contentAnimY }
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theme.bentoPadding
                    spacing: Theme.bentoSpacing

                    // Header BentoCard: Title + Clear All
                    BentoCard {
                        padV: 8
                        padH: 10

                        Item {
                            width: parent.width
                            height: 22

                            Row {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "bell"
                                    size: 14
                                    color: Theme.accent
                                }

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "title"
                                    text: Strings.notificationsTitle
                                    color: Theme.textPrimary
                                }
                            }

                            Rectangle {
                                visible: NotificationService.history.length > 0
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                height: 22
                                implicitWidth: clearTxt.implicitWidth + 10
                                radius: Theme.bentoRowRadius
                                color: "transparent"

                                StateOverlay {
                                    hovered: clearMouse.containsMouse
                                    pressed: clearMouse.pressed
                                }

                                transformOrigin: Item.Center
                                scale: clearMouse.pressed ? Theme.pressScaleButton : 1.0
                                Behavior on scale {
                                    NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                                }

                                UiText {
                                    id: clearTxt
                                    anchors.centerIn: parent
                                    role: "micro"
                                    font.weight: Font.Medium
                                    text: Strings.notificationsClearAll
                                    color: clearMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary
                                }

                                MouseArea {
                                    id: clearMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        NotificationService.clearHistory();
                                        ControlCenterService.hide();
                                    }
                                }
                            }
                        }
                    }

                    // History list or clean empty state
                    BentoCard {
                        pad: 6

                        Item {
                            width: parent.width
                            height: NotificationService.history.length === 0
                                ? 72
                                : Math.min(340, histList.contentHeight)

                            // Sober empty state
                            Column {
                                visible: NotificationService.history.length === 0
                                anchors.centerIn: parent
                                spacing: 6

                                Icon {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    name: "bell"
                                    size: 18
                                    color: Theme.textMuted
                                }

                                UiText {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    role: "caption"
                                    text: Strings.notificationsEmpty
                                    color: Theme.textMuted
                                }
                            }

                            ListView {
                                id: histList
                                visible: NotificationService.history.length > 0
                                anchors.fill: parent
                                clip: true
                                spacing: 0
                                boundsBehavior: Flickable.StopAtBounds
                                model: NotificationService.history

                                ScrollBar.vertical: ScrollBar {
                                    policy: histList.contentHeight > histList.height + 2 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                                    width: 6
                                    background: Item {}
                                    contentItem: Rectangle {
                                        implicitWidth: 4
                                        radius: 2
                                        color: Theme.textMuted
                                        opacity: 0.35
                                    }
                                }

                                delegate: Rectangle {
                                    id: histRow
                                    required property var modelData
                                    required property int index
                                    readonly property string rowLevel: (modelData && modelData.level)
                                        ? modelData.level
                                        : ((modelData && modelData.critical) ? "error" : "normal")
                                    width: histList.width - (histList.contentHeight > histList.height + 2 ? 8 : 0)
                                    height: histCol.implicitHeight + 14
                                    radius: Theme.bentoRowRadius
                                    color: "transparent"

                                    // 1px horizontal hairline separating grouped notification rows
                                    Rectangle {
                                        visible: histRow.index > 0
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.leftMargin: 6
                                        anchors.rightMargin: 6
                                        height: 1
                                        color: Theme.borderHairline
                                    }

                                    StateOverlay {
                                        hovered: histRowMouse.containsMouse
                                        pressed: histRowMouse.pressed
                                    }

                                    // 2px left Coral hover marker (matches sidebar accent language)
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 1
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.topMargin: 8
                                        anchors.bottomMargin: 8
                                        width: 2
                                        radius: 1
                                        color: histRow.rowLevel === "error"
                                            ? Theme.danger
                                            : (histRow.rowLevel === "warning" ? Theme.warning : Theme.accent)
                                        opacity: histRowMouse.containsMouse ? 1.0 : 0.0

                                        Behavior on opacity {
                                            enabled: Theme.motionEnabled
                                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    MouseArea {
                                        id: histRowMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (histRow.modelData) {
                                                NotificationService.activateNotification(histRow.modelData);
                                                ControlCenterService.hide();
                                            }
                                        }
                                    }

                                    Column {
                                        id: histCol
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: 7
                                        spacing: 2

                                        Item {
                                            width: parent.width
                                            height: 16

                                            UiText {
                                                anchors.left: parent.left
                                                anchors.right: timeRow.left
                                                anchors.rightMargin: 6
                                                anchors.verticalCenter: parent.verticalCenter
                                                role: "micro"
                                                font.weight: Font.DemiBold
                                                text: (histRow.modelData && histRow.modelData.appName)
                                                    ? histRow.modelData.appName
                                                    : Strings.notificationFallbackApp
                                                color: histRow.rowLevel === "error"
                                                    ? Theme.danger
                                                    : (histRow.rowLevel === "warning" ? Theme.warning : Theme.textMuted)
                                                elide: Text.ElideRight
                                            }

                                            Row {
                                                id: timeRow
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 4

                                                UiText {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    role: "micro"
                                                    tabular: true
                                                    text: histRow.modelData
                                                        ? NotificationService.formatTimestamp(histRow.modelData.timestamp)
                                                        : ""
                                                    color: Theme.textMuted
                                                }

                                                Rectangle {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: 18
                                                    height: 18
                                                    radius: 4
                                                    color: "transparent"

                                                    StateOverlay {
                                                        hovered: delMouse.containsMouse
                                                        pressed: delMouse.pressed
                                                    }

                                                    Icon {
                                                        anchors.centerIn: parent
                                                        name: "x"
                                                        size: 12
                                                        color: delMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                                                    }

                                                    MouseArea {
                                                        id: delMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (histRow.modelData) {
                                                                NotificationService.removeHistoryItem(histRow.modelData.id);
                                                                if (NotificationService.history.length === 0) {
                                                                    ControlCenterService.hide();
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        UiText {
                                            visible: Boolean(histRow.modelData && histRow.modelData.summary)
                                            width: parent.width
                                            role: "body"
                                            font.weight: Font.DemiBold
                                            text: histRow.modelData ? histRow.modelData.summary : ""
                                            color: Theme.textPrimary
                                            wrapMode: Text.WordWrap
                                            maximumLineCount: 2
                                            elide: Text.ElideRight
                                        }

                                        UiText {
                                            visible: Boolean(histRow.modelData && histRow.modelData.body)
                                            width: parent.width
                                            role: "caption"
                                            text: histRow.modelData ? histRow.modelData.body : ""
                                            color: Theme.textSecondary
                                            wrapMode: Text.WordWrap
                                            maximumLineCount: 3
                                            elide: Text.ElideRight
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
