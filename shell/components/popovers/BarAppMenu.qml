import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../i18n"
import "../../services"
import "../ui"

// Right-click menu of an app in the bar's window strip: pin or unpin it, close its window.
// Same look and motion as the tray context menu. Built on first open, then kept.
Loader {
    id: appMenuLoader

    readonly property bool isOpen: ControlCenterService.appMenuOpen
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
    // compositor hold the next frame, which showed as a hitch mid-animation
    property bool focusReady: false
    Timer {
        id: focusDelay
        interval: Theme.animPopoverIn + 40
        onTriggered: appMenuLoader.focusReady = appMenuLoader.isOpen
    }
    function _syncShown() {
        if (!item || !item.contentItem) {
            return;
        }
        item.contentItem.visible = isOpen || closing;
        if (isOpen) {
            if (!focusReady) {
                focusDelay.restart();
            }
        } else {
            focusDelay.stop();
            focusReady = false;
        }
    }
    sourceComponent: appMenuComponent

    onIsOpenChanged: {
        _syncShown();
        if (isOpen) {
            closing = false;
            if (item && item.playEnter) {
                item.playEnter();
            }
        } else if (item && item.playExit) {
            closing = true;
            item.playExit();
        }
        _syncShown();
    }

    Component {
        id: appMenuComponent

        PanelWindow {
            id: menuWin

            readonly property bool isFolder: ControlCenterService.appMenuKind === "folder"
            readonly property string folderId: ControlCenterService.appMenuFolderId
            readonly property string appId: ControlCenterService.appMenuAppId
            readonly property string entryId: ControlCenterService.appMenuEntryId
            readonly property string windowId: ControlCenterService.appMenuWindowId
            readonly property bool canPin: appId.length > 0 && entryId.length > 0
            readonly property bool pinned: SettingsService.barPinnedApps.length >= 0 && SettingsService.isAppPinned(appId)
            readonly property string inFolder: SettingsService.barPinnedApps.length >= 0 ? SettingsService.folderOfApp(appId) : ""
            readonly property var folders: SettingsService.barPinnedApps.filter(p => p.folder)

            readonly property var currentFolder: SettingsService.barPinnedApps.length >= 0 ? SettingsService.pinnedFolder(folderId) : null
            readonly property string currentFolderIcon: currentFolder ? (currentFolder.icon || "") : ""

            // "main" | "folders" (pick where to move the app) | "name" (new or renamed folder)
            // | "icons" (the folder's icon)
            property string view: "main"
            property string nameAction: ""   // "new" | "rename"

            // Rows: [{ key, icon, label, chevron }]
            readonly property var rows: {
                const out = [];
                if (view === "folders") {
                    out.push({ key: "back", icon: "chevron-left", label: Strings.barMenuBack });
                    for (let i = 0; i < folders.length; ++i) {
                        if (folders[i].id !== inFolder) {
                            out.push({ key: "to:" + folders[i].id, icon: "folder", label: folders[i].name });
                        }
                    }
                    out.push({ key: "newFolder", icon: "folder-plus", label: Strings.barNewFolder });
                    return out;
                }
                if (view === "icons") {
                    out.push({ key: "back", icon: "chevron-left", label: Strings.barMenuBack });
                    out.push({ key: "icon:", icon: "layout-grid", label: Strings.barFolderAppIcons, checked: currentFolderIcon.length === 0 });
                    return out;
                }
                if (isFolder) {
                    out.push({ key: "icons", icon: currentFolderIcon || "folder", label: Strings.barFolderIcon, chevron: true });
                    out.push({ key: "rename", icon: "pencil", label: Strings.barRenameFolder });
                    out.push({ key: "deleteFolder", icon: "trash-2", label: Strings.barDeleteFolder });
                    return out;
                }
                if (canPin || pinned) {
                    if (inFolder.length > 0) {
                        out.push({ key: "outOfFolder", icon: "folder", label: Strings.barRemoveFromFolder });
                    }
                    out.push({
                        key: "folders",
                        icon: "folder",
                        label: pinned ? Strings.barMoveToFolder : Strings.barPinToFolder,
                        chevron: true
                    });
                    out.push(pinned
                        ? { key: "unpin", icon: "pin-off", label: Strings.barUnpinApp }
                        : { key: "pin", icon: "pin", label: Strings.barPinApp });
                }
                if (windowId.length > 0) {
                    out.push({ key: "close", icon: "x", label: Strings.barCloseWindow });
                }
                return out;
            }

            function showNameField(action) {
                nameAction = action;
                const current = action === "rename" ? SettingsService.pinnedFolder(folderId) : null;
                nameField.text = current ? current.name : "";
                view = "name";
                nameField.focusInput();
                nameField.inputItem.selectAll();
            }

            function applyName() {
                const name = nameField.text;
                if (nameAction === "rename") {
                    SettingsService.renameFolder(folderId, name);
                } else {
                    SettingsService.createFolderWithApp(name, appId, entryId);
                }
                ControlCenterService.closeAppMenu();
            }

            function activate(key) {
                if (key === "folders") {
                    view = "folders";
                    return;
                }
                if (key === "icons") {
                    view = "icons";
                    return;
                }
                if (key.indexOf("icon:") === 0) {
                    SettingsService.setFolderIcon(folderId, key.substring(5));
                    ControlCenterService.closeAppMenu();
                    return;
                }
                if (key === "back") {
                    view = "main";
                    return;
                }
                if (key === "newFolder") {
                    showNameField("new");
                    return;
                }
                if (key === "rename") {
                    showNameField("rename");
                    return;
                }
                if (key === "pin") {
                    SettingsService.pinApp(appId, entryId);
                } else if (key === "unpin") {
                    SettingsService.unpinApp(appId);
                } else if (key === "outOfFolder") {
                    SettingsService.removeAppFromFolder(appId);
                } else if (key === "deleteFolder") {
                    SettingsService.deleteFolder(folderId);
                } else if (key.indexOf("to:") === 0) {
                    SettingsService.moveAppToFolder(appId, entryId, key.substring(3));
                } else if (key === "close" && windowId.length > 0) {
                    UmbrielService.closeWindow(windowId);
                }
                ControlCenterService.closeAppMenu();
            }

            // Reopening the menu for another app starts over
            Connections {
                target: ControlCenterService
                function onAppMenuOpenChanged() {
                    if (ControlCenterService.appMenuOpen) {
                        menuWin.view = "main";
                    }
                }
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

            screen: ControlCenterService.appMenuScreen
                ? ControlCenterService.appMenuScreen
                : ((Quickshell.screens && Quickshell.screens.length > 0) ? Quickshell.screens[0] : null)

            readonly property int menuWidth: 208
            readonly property real screenW: screen ? screen.width : 1920
            readonly property int clampedLeft: Math.round(
                Math.max(
                    Theme.barSideMargin,
                    Math.min(
                        screenW - menuWidth - Theme.barSideMargin,
                        ControlCenterService.appMenuAnchorX - (menuWidth / 2)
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

            mask: Region {
                item: (appMenuLoader.isOpen || appMenuLoader.closing) ? popoverCard : null
            }

            WlrLayershell.namespace: "kj-popover"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: appMenuLoader.focusReady
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None

            Item {
                id: keyHandler
                focus: true
                Keys.onEscapePressed: {
                    if (menuWin.view !== "main") {
                        menuWin.view = "main";
                    } else {
                        ControlCenterService.closeAppMenu();
                    }
                }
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

                ParallelAnimation {
                    id: exitAnim
                    onFinished: appMenuLoader.closing = false
                    NumberAnimation {
                        target: menuContent; property: "opacity"
                        to: 0.0; duration: Theme.motionEnabled ? Math.round(65 * Theme.motionScale) : 0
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

                        // App name
                        UiText {
                            visible: ControlCenterService.appMenuTitle.length > 0
                            width: parent.width
                            leftPadding: 8
                            rightPadding: 8
                            height: 24
                            verticalAlignment: Text.AlignVCenter
                            role: "caption"
                            font.weight: Font.DemiBold
                            text: ControlCenterService.appMenuTitle
                            color: Theme.textMuted
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            visible: ControlCenterService.appMenuTitle.length > 0
                            width: parent.width - 12
                            anchors.horizontalCenter: parent.horizontalCenter
                            height: 1
                            color: Theme.borderHairline
                        }

                        // Folder name, when creating or renaming a folder
                        TextField {
                            id: nameField
                            visible: menuWin.view === "name"
                            width: parent.width
                            fieldHeight: 32
                            placeholder: Strings.barFolderNameHint
                            onAccepted: menuWin.applyName()
                            onEscaped: {
                                menuWin.view = "main";
                                keyHandler.forceActiveFocus();
                            }
                        }

                        Repeater {
                            model: menuWin.view === "name" ? [] : menuWin.rows

                            delegate: Rectangle {
                                id: rowItem
                                required property var modelData
                                width: parent ? parent.width : 0
                                height: 30
                                radius: Theme.bentoRowRadius
                                color: "transparent"

                                Rectangle {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: Theme.accentSubtle
                                    opacity: rowMouse.containsMouse ? 1.0 : 0.0
                                    Behavior on opacity {
                                        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                    }
                                }

                                transformOrigin: Item.Center
                                scale: rowMouse.pressed ? Theme.pressScaleButton : 1.0
                                Behavior on scale {
                                    NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                                }

                                Row {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: rowItem.modelData.icon
                                        size: 14
                                        color: rowMouse.containsMouse ? Theme.accent : Theme.textSecondary
                                    }

                                    UiText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - 22 - ((rowItem.modelData.chevron || rowItem.modelData.checked) ? 20 : 0)
                                        role: "body"
                                        text: rowItem.modelData.label
                                        color: Theme.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    Icon {
                                        visible: Boolean(rowItem.modelData.checked)
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: "check"
                                        size: 12
                                        color: Theme.accent
                                    }

                                    Icon {
                                        visible: Boolean(rowItem.modelData.chevron)
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: "chevron-right"
                                        size: 12
                                        color: rowMouse.containsMouse ? Theme.accent : Theme.textMuted
                                    }
                                }

                                MouseArea {
                                    id: rowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: menuWin.activate(rowItem.modelData.key)
                                }
                            }
                        }

                        // Icons to choose for the folder, five per row
                        Grid {
                            visible: menuWin.view === "icons"
                            anchors.horizontalCenter: parent.horizontalCenter
                            columns: 5
                            spacing: 4

                            Repeater {
                                model: menuWin.view === "icons" ? SettingsService.folderIconChoices : []

                                delegate: Rectangle {
                                    id: iconCell
                                    required property string modelData
                                    readonly property bool chosen: menuWin.currentFolderIcon === modelData
                                    width: 32
                                    height: 32
                                    radius: Theme.bentoRowRadius
                                    color: chosen ? Theme.accentSubtle : "transparent"
                                    border.width: chosen ? Theme.borderWidth : 0
                                    border.color: Theme.accentBorder

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: Theme.accentSubtle
                                        opacity: iconCellMouse.containsMouse && !iconCell.chosen ? 1.0 : 0.0
                                        Behavior on opacity {
                                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    Icon {
                                        anchors.centerIn: parent
                                        name: iconCell.modelData
                                        size: 16
                                        color: (iconCell.chosen || iconCellMouse.containsMouse) ? Theme.accent : Theme.textPrimary
                                    }

                                    MouseArea {
                                        id: iconCellMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: menuWin.activate("icon:" + iconCell.modelData)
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
