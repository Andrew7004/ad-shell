import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../services"
import "../ui"

// Custom Ceramic Coral SystemTray context menu powered by QsMenuOpener (pure DBusMenu, no QApplication needed).
// Lazy-loaded: active is false at rest (0 idle RAM/CPU).
Loader {
    id: trayMenuLoader

    readonly property bool isOpen: ControlCenterService.trayMenuOpen && ControlCenterService.trayMenuHandle !== null
    property bool closing: false

    active: isOpen || closing
    sourceComponent: trayMenuComponent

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
        id: trayMenuComponent

        PanelWindow {
            id: menuWin

            // Submenu navigation stack: [{ handle: QsMenuHandle, title: string }]
            property var menuStack: ControlCenterService.trayMenuHandle
                ? [{ handle: ControlCenterService.trayMenuHandle, title: ControlCenterService.trayMenuTitle }]
                : []
            readonly property var currentLevel: menuStack.length > 0 ? menuStack[menuStack.length - 1] : null
            readonly property var currentMenuHandle: currentLevel ? currentLevel.handle : null
            readonly property string currentTitle: currentLevel ? (currentLevel.title || "") : ""
            readonly property bool isSubmenu: menuStack.length > 1
            readonly property real dpr: Math.max(1, screen ? screen.devicePixelRatio : 1)

            function cleanLabel(raw) {
                if (!raw) {
                    return "";
                }
                // Strip Qt/GTK mnemonic ampersands (&Quit -> Quit) while preserving escaped &&
                return String(raw).replace(/&&/g, "\u0001").replace(/&/g, "").replace(/\u0001/g, "&").trim();
            }

            function resetToRoot() {
                menuStack = ControlCenterService.trayMenuHandle
                    ? [{ handle: ControlCenterService.trayMenuHandle, title: ControlCenterService.trayMenuTitle }]
                    : [];
                menuFlick.contentY = 0;
            }

            function pushSubmenu(entry) {
                if (!entry) {
                    return;
                }
                const next = menuStack.slice();
                next.push({ handle: entry, title: cleanLabel(entry.text) });
                menuStack = next;
                menuFlick.contentY = 0;
            }

            function popSubmenu() {
                if (menuStack.length <= 1) {
                    ControlCenterService.closeTrayMenu();
                    return;
                }
                menuStack = menuStack.slice(0, menuStack.length - 1);
                menuFlick.contentY = 0;
            }

            function playEnter() {
                exitAnim.stop();
                menuContent.opacity = Theme.motionEnabled ? 0.0 : 1.0;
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

            Connections {
                target: ControlCenterService
                function onTrayMenuHandleChanged() {
                    if (ControlCenterService.trayMenuHandle) {
                        menuWin.resetToRoot();
                    }
                }
            }

            QsMenuOpener {
                id: menuOpener
                menu: menuWin.currentMenuHandle
            }

            screen: ControlCenterService.trayMenuScreen
                ? ControlCenterService.trayMenuScreen
                : ((Quickshell.screens && Quickshell.screens.length > 0) ? Quickshell.screens[0] : null)

            readonly property int menuWidth: 236
            readonly property int maxListHeight: 380
            readonly property real screenW: screen ? screen.width : 1920
            readonly property int clampedLeft: Math.round(
                Math.max(
                    Theme.barSideMargin,
                    Math.min(
                        screenW - menuWidth - Theme.barSideMargin,
                        ControlCenterService.trayMenuAnchorX - (menuWidth / 2)
                    )
                )
            )

            anchors {
                top: true
                left: true
            }

            margins {
                top: Theme.popoverTopOffset - 8
                left: clampedLeft
            }

            implicitWidth: menuWidth
            implicitHeight: Math.max(44, menuContent.implicitHeight + (Theme.bentoPadding * 2)) + 8
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "kj-popover"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: trayMenuLoader.isOpen
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None

            Item {
                id: keyHandler
                focus: true
                Keys.onEscapePressed: menuWin.popSubmenu()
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
                                target: menuContent; property: "opacity"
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
                    onFinished: trayMenuLoader.closing = false
                    NumberAnimation {
                        target: menuContent; property: "opacity"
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
                    id: menuContent
                    opacity: Theme.motionEnabled ? 0.0 : 1.0
                    transform: Translate { y: popoverCard.contentAnimY }
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Theme.bentoPadding
                    pad: 5

                    Column {
                        width: parent.width
                        spacing: 2

                        // Optional header: clickable Back bar in submenus, or compact app title at root
                        Rectangle {
                            visible: menuWin.isSubmenu || menuWin.currentTitle.length > 0
                            width: parent.width
                            height: menuWin.isSubmenu ? 28 : 24
                            radius: Theme.bentoRowRadius
                            color: "transparent"

                            Rectangle {
                                visible: menuWin.isSubmenu
                                anchors.fill: parent
                                radius: parent.radius
                                color: Theme.accentSubtle
                                opacity: backMouse.containsMouse ? 1.0 : 0.0
                                Behavior on opacity {
                                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                }
                            }

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: menuWin.isSubmenu ? 6 : 8
                                anchors.rightMargin: 8
                                spacing: 6

                                Icon {
                                    visible: menuWin.isSubmenu
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "chevron-left"
                                    size: 13
                                    color: backMouse.containsMouse ? Theme.accent : Theme.textSecondary
                                }

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - (menuWin.isSubmenu ? 19 : 0)
                                    role: menuWin.isSubmenu ? "title" : "caption"
                                    font.weight: Font.DemiBold
                                    text: menuWin.currentTitle
                                    color: menuWin.isSubmenu ? Theme.textPrimary : Theme.textMuted
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: backMouse
                                enabled: menuWin.isSubmenu
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: menuWin.isSubmenu ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: menuWin.popSubmenu()
                            }
                        }

                        Rectangle {
                            visible: menuWin.isSubmenu || menuWin.currentTitle.length > 0
                            width: parent.width - 12
                            anchors.horizontalCenter: parent.horizontalCenter
                            height: 1
                            color: Theme.borderHairline
                        }

                        Flickable {
                            id: menuFlick
                            width: parent.width
                            height: Math.min(menuWin.maxListHeight, Math.max(28, entriesColumn.implicitHeight))
                            contentWidth: width
                            contentHeight: entriesColumn.implicitHeight
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: contentHeight > height

                            Column {
                                id: entriesColumn
                                width: parent.width
                                spacing: 2

                                Repeater {
                                    model: menuOpener.children

                                    delegate: Item {
                                        id: entryDelegate
                                        required property var modelData
                                        readonly property bool isSep: modelData ? modelData.isSeparator : false
                                        readonly property bool isEnabled: modelData ? modelData.enabled : false
                                        readonly property bool hasSub: modelData ? modelData.hasChildren : false
                                        readonly property int btnType: modelData ? modelData.buttonType : QsMenuButtonType.None
                                        readonly property bool isChecked: modelData && modelData.checkState === Qt.Checked
                                        readonly property string entryIcon: modelData ? (modelData.icon || "") : ""
                                        readonly property bool hasLeftSlot: btnType !== QsMenuButtonType.None || entryIcon.length > 0

                                        width: entriesColumn.width
                                        height: isSep ? 9 : 30

                                        // Separator row
                                        Rectangle {
                                            visible: entryDelegate.isSep
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.leftMargin: 6
                                            anchors.rightMargin: 6
                                            height: 1
                                            color: Theme.borderHairline
                                        }

                                        // Interactive action / submenu row
                                        Rectangle {
                                            visible: !entryDelegate.isSep
                                            anchors.fill: parent
                                            radius: Theme.bentoRowRadius
                                            color: "transparent"

                                            // Opacity-only Coral tint hover (zero muddy alpha-color interpolation)
                                            Rectangle {
                                                anchors.fill: parent
                                                radius: parent.radius
                                                color: Theme.accentSubtle
                                                opacity: (entryDelegate.isEnabled && entryMouse.containsMouse) ? 1.0 : 0.0
                                                Behavior on opacity {
                                                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                                }
                                            }

                                            transformOrigin: Item.Center
                                            scale: (entryDelegate.isEnabled && entryMouse.pressed) ? Theme.pressScaleButton : 1.0
                                            Behavior on scale {
                                                NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                                            }

                                            Row {
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 8
                                                spacing: 8

                                                // Left indicator: checkbox, radio dot, or DBusMenu icon
                                                Item {
                                                    visible: entryDelegate.hasLeftSlot
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: 15
                                                    height: 15

                                                    Icon {
                                                        visible: entryDelegate.btnType === QsMenuButtonType.CheckBox && entryDelegate.isChecked
                                                        anchors.centerIn: parent
                                                        name: "check"
                                                        size: 13
                                                        color: Theme.accent
                                                    }

                                                    Rectangle {
                                                        visible: entryDelegate.btnType === QsMenuButtonType.RadioButton
                                                        anchors.centerIn: parent
                                                        width: 11
                                                        height: 11
                                                        radius: 5.5
                                                        color: "transparent"
                                                        border.width: 1.5
                                                        border.color: entryDelegate.isChecked ? Theme.accent : Theme.borderSubtle

                                                        Rectangle {
                                                            visible: entryDelegate.isChecked
                                                            anchors.centerIn: parent
                                                            width: 5
                                                            height: 5
                                                            radius: 2.5
                                                            color: Theme.accent
                                                        }
                                                    }

                                                    Image {
                                                        visible: entryDelegate.btnType === QsMenuButtonType.None && entryDelegate.entryIcon.length > 0
                                                        anchors.centerIn: parent
                                                        width: 14
                                                        height: 14
                                                        source: entryDelegate.entryIcon
                                                        sourceSize: Qt.size(Math.round(14 * menuWin.dpr), Math.round(14 * menuWin.dpr))
                                                        fillMode: Image.PreserveAspectFit
                                                        smooth: true
                                                        mipmap: false
                                                        opacity: entryDelegate.isEnabled ? 1.0 : 0.45
                                                    }
                                                }

                                                UiText {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: parent.width
                                                        - (entryDelegate.hasLeftSlot ? 23 : 0)
                                                        - (entryDelegate.hasSub ? 20 : 0)
                                                    role: "body"
                                                    font.weight: entryDelegate.isChecked ? Font.Medium : Font.Normal
                                                    text: menuWin.cleanLabel(entryDelegate.modelData ? entryDelegate.modelData.text : "")
                                                    color: entryDelegate.isEnabled
                                                        ? Theme.textPrimary
                                                        : Theme.textMuted
                                                    opacity: entryDelegate.isEnabled ? 1.0 : 0.55
                                                    elide: Text.ElideRight
                                                }

                                                Icon {
                                                    visible: entryDelegate.hasSub
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    name: "chevron-right"
                                                    size: 12
                                                    color: (entryDelegate.isEnabled && entryMouse.containsMouse)
                                                        ? Theme.accent
                                                        : Theme.textMuted
                                                }
                                            }

                                            MouseArea {
                                                id: entryMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                enabled: entryDelegate.isEnabled
                                                cursorShape: entryDelegate.isEnabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                onClicked: {
                                                    const entry = entryDelegate.modelData;
                                                    if (!entry || !entry.enabled) {
                                                        return;
                                                    }
                                                    if (entry.hasChildren) {
                                                        menuWin.pushSubmenu(entry);
                                                    } else {
                                                        entry.triggered();
                                                        ControlCenterService.closeTrayMenu();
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
