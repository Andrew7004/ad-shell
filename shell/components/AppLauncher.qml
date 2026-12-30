import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../i18n"
import "../services"
import "ui"

Loader {
    id: launcherLoader
    readonly property bool isOpen: LauncherService.open
    property bool closing: false

    active: isOpen || closing
    sourceComponent: launcherWindowComponent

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
        id: launcherWindowComponent

        PanelWindow {
            id: overlayWindow

            function playEnter() {
                exitAnim.stop();
                contentColumn.opacity = Theme.motionEnabled ? 0.0 : 1.0;
                panel.contentAnimY = Theme.motionEnabled ? -4 : 0;
                searchInput.forceActiveFocus();
                if (Theme.motionEnabled) {
                    // Hold the start pose until frames are flowing: mapping the layer surface takes
                    // ~100 ms and its first frame stalls another ~50 ms, which used to eat most of
                    // the enter animation and make it look like a stutter.
                    enterAnim.stop();
                    panel.opacity = 0.0;
                    panel.animY = -8;
                    enterGate.frames = 0;
                    enterGate.start();
                } else {
                    enterAnim.restart();
                }
            }

            // One-shot gate for playEnter(): runs only between an open and the enter animation's start
            FrameAnimation {
                id: enterGate
                property int frames: 0
                running: false
                onTriggered: {
                    frames++;
                    if (frames >= 2) {
                        stop();
                        enterAnim.restart();
                    }
                }
            }
            function playExit() {
                enterGate.stop();
                enterAnim.stop();
                exitAnim.restart();
            }

            // Favorites (the apps pinned to the bar) come first while nothing is typed
            readonly property var filteredEntries: {
                const list = LauncherService.filterEntries(searchInput.text, LauncherService.applications);
                const favs = SettingsService.pinnedEntryIds();
                if (searchInput.text.trim().length > 0 || favs.length === 0) {
                    return list;
                }
                // Favorites in bar order, then the rest as they came (sort is not stable here)
                const top = [];
                const rest = [];
                for (let i = 0; i < list.length; ++i) {
                    (favs.indexOf(list[i].id) >= 0 ? top : rest).push(list[i]);
                }
                top.sort((a, b) => favs.indexOf(a.id) - favs.indexOf(b.id));
                return top.concat(rest);
            }

            // Window app id the bar will see for the entry: an open window's own, else a guess
            // (snap "brave_brave" -> "brave", else StartupWMClass, else the .desktop id)
            function windowAppIdFor(entry) {
                const wins = UmbrielService.allWindowsById;
                for (const id in wins) {
                    if (wins[id].entryId === entry.id && wins[id].appId) {
                        return String(wins[id].appId).toLowerCase();
                    }
                }
                const base = String(entry.id || "").replace(/\.desktop$/, "");
                const sep = base.indexOf("_");
                if (sep > 0 && sep < base.length - 1) {
                    return base.substring(sep + 1).toLowerCase();
                }
                return String(entry.startupClass || base).toLowerCase();
            }

            function toggleFavorite(entry) {
                if (!entry || !entry.id) {
                    return;
                }
                if (SettingsService.isEntryPinned(entry.id)) {
                    SettingsService.unpinEntry(entry.id);
                } else {
                    SettingsService.pinApp(windowAppIdFor(entry), entry.id);
                }
            }

            onFilteredEntriesChanged: {
                appList.currentIndex = filteredEntries.length > 0 ? 0 : -1;
            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "kj-launcher"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            Component.onCompleted: {
                playEnter();
            }

            // Click outside to dismiss
            MouseArea {
                anchors.fill: parent
                onClicked: LauncherService.hide()
            }

            SurfaceCard {
                id: panel
                color: Theme.toneFrostedBg
                width: Theme.launcherWidth
                height: contentColumn.implicitHeight
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: Theme.barTopMargin + Theme.barHeight + Theme.space4

                property real animY: Theme.motionEnabled ? -8 : 0
                property real contentAnimY: Theme.motionEnabled ? -4 : 0
                transform: Translate { y: panel.animY }
                opacity: Theme.motionEnabled ? Theme.animBlurOpacityFloor : 1.0

                // Uniform Two-Phase Peel: no clip wrapper (intact 16px corners), no scale (zero NativeRendering jitter)
                ParallelAnimation {
                    id: enterAnim
                    NumberAnimation {
                        target: panel; property: "animY"
                        from: Theme.motionEnabled ? -8 : 0; to: 0
                        duration: Theme.animPopoverIn
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: panel; property: "opacity"
                        from: Theme.motionEnabled ? Theme.animBlurOpacityFloor : 1.0; to: 1.0
                        duration: Theme.animOpacityIn
                        easing.type: Easing.OutCubic
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: Theme.motionLevel === "spring" ? 25 : 0 }
                        ParallelAnimation {
                            NumberAnimation {
                                target: contentColumn; property: "opacity"
                                from: Theme.motionEnabled ? 0.0 : 1.0; to: 1.0
                                duration: Theme.motionEnabled ? Math.round(130 * Theme.motionScale) : 0
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                target: panel; property: "contentAnimY"
                                from: Theme.motionEnabled ? -4 : 0; to: 0
                                duration: Theme.motionEnabled ? Math.round(140 * Theme.motionScale) : 0
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                ParallelAnimation {
                    id: exitAnim
                    onFinished: launcherLoader.closing = false
                    NumberAnimation {
                        target: contentColumn; property: "opacity"
                        to: 0.0; duration: Theme.motionEnabled ? Math.round(65 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: panel; property: "contentAnimY"
                        to: -4; duration: Theme.motionEnabled ? Math.round(65 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: panel; property: "animY"
                        to: -6; duration: Theme.motionEnabled ? Math.round(105 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: panel; property: "opacity"
                        to: 0.0; duration: Theme.motionEnabled ? Math.round(105 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                }

                // Prevent clicks inside the panel from dismissing the overlay
                MouseArea {
                    anchors.fill: parent
                }

                Column {
                    id: contentColumn
                    width: parent.width
                    opacity: Theme.motionEnabled ? 0.0 : 1.0
                    transform: Translate { y: panel.contentAnimY }

                    // Search field (no decorative badges or kbd pills)
                    Item {
                        width: parent.width
                        height: 44

                        Icon {
                            id: searchIcon
                            anchors.left: parent.left
                            anchors.leftMargin: Theme.space4
                            anchors.verticalCenter: parent.verticalCenter
                            name: "search"
                            size: 16
                            color: searchInput.activeFocus ? Theme.accent : Theme.textMuted
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: searchInput.activeFocus ? 1.5 : 1
                            color: searchInput.activeFocus ? Theme.accent : Theme.borderHairline
                        }

                        UiText {
                            anchors.left: searchIcon.right
                            anchors.leftMargin: Theme.space3
                            anchors.right: parent.right
                            anchors.rightMargin: Theme.space4
                            anchors.verticalCenter: parent.verticalCenter
                            role: "title"
                            font.weight: Font.Normal
                            text: Strings.launcherSearchPlaceholder
                            color: Theme.textMuted
                            visible: searchInput.text.length === 0
                        }

                        TextInput {
                            id: searchInput
                            anchors.left: searchIcon.right
                            anchors.leftMargin: Theme.space3
                            anchors.right: parent.right
                            anchors.rightMargin: Theme.space4
                            anchors.verticalCenter: parent.verticalCenter
                            renderType: Theme.fontRenderType
                            color: Theme.textPrimary
                            selectionColor: Theme.surfaceHover
                            selectedTextColor: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeMd
                            clip: true

                            Keys.onEscapePressed: LauncherService.hide()

                            Keys.onDownPressed: {
                                if (overlayWindow.filteredEntries.length > 0) {
                                    appList.currentIndex = Math.min(
                                        appList.currentIndex + 1,
                                        overlayWindow.filteredEntries.length - 1
                                    );
                                }
                            }

                            Keys.onUpPressed: {
                                if (overlayWindow.filteredEntries.length > 0) {
                                    appList.currentIndex = Math.max(appList.currentIndex - 1, 0);
                                }
                            }

                            Keys.onReturnPressed: {
                                if (appList.currentIndex >= 0 && appList.currentIndex < overlayWindow.filteredEntries.length) {
                                    LauncherService.launch(overlayWindow.filteredEntries[appList.currentIndex]);
                                }
                            }

                            Keys.onEnterPressed: {
                                if (appList.currentIndex >= 0 && appList.currentIndex < overlayWindow.filteredEntries.length) {
                                    LauncherService.launch(overlayWindow.filteredEntries[appList.currentIndex]);
                                }
                            }
                        }
                    }

                    // Application list (no outer icon boxes, no footer)
                    Item {
                        width: parent.width
                        height: overlayWindow.filteredEntries.length > 0
                            ? Math.min(appList.contentHeight, Theme.launcherMaxListHeight) + Theme.space3
                            : 56

                        ListView {
                            id: appList
                            anchors.fill: parent
                            anchors.margins: 6
                            visible: overlayWindow.filteredEntries.length > 0
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            spacing: 2
                            model: overlayWindow.filteredEntries
                            currentIndex: overlayWindow.filteredEntries.length > 0 ? 0 : -1
                            highlightFollowsCurrentItem: true
                            highlightMoveDuration: Theme.motionEnabled ? Math.round(135 * Theme.motionScale) : 0
                            highlightMoveVelocity: -1

                            readonly property bool scrollable: contentHeight > height + 2

                            highlight: Rectangle {
                                width: appList.width - (appList.scrollable ? 8 : 0)
                                height: 44
                                radius: Theme.radiusControl
                                color: Theme.toneInsetBg
                                border.width: Theme.borderWidth
                                border.color: Theme.borderHairline

                                // Surgical 3px Coral left selection indicator gliding smoothly with selection
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 3
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    anchors.topMargin: 10
                                    anchors.bottomMargin: 10
                                    width: 3
                                    radius: 1.5
                                    color: Theme.accent
                                }
                            }

                            ScrollBar.vertical: ScrollBar {
                                policy: appList.scrollable ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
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
                                id: rowItem
                                required property var modelData
                                required property int index

                                readonly property bool isSelected: index === appList.currentIndex
                                readonly property bool isFavorite: SettingsService.barPinnedApps.length >= 0
                                    && Boolean(modelData) && SettingsService.isEntryPinned(modelData.id)
                                readonly property string resolvedIcon: {
                                    if (!modelData) {
                                        return "";
                                    }
                                    if (modelData.iconPath && modelData.iconPath.length > 0) {
                                        return modelData.iconPath;
                                    }
                                    return modelData.icon ? Quickshell.iconPath(modelData.icon, true) : "";
                                }

                                width: appList.width - (appList.scrollable ? 8 : 0)
                                height: 44
                                radius: Theme.radiusControl
                                color: "transparent"

                                StateOverlay {
                                    hovered: false
                                    pressed: rowMouseArea.pressed
                                }

                                Item {
                                    anchors.fill: parent
                                    transform: Translate {
                                        x: (rowItem.isSelected && Theme.motionEnabled) ? 3 : 0
                                        Behavior on x {
                                            NumberAnimation {
                                                duration: Theme.motionEnabled ? Math.round(115 * Theme.motionScale) : 0
                                                easing.type: Easing.OutCubic
                                            }
                                        }
                                    }

                                    // Real .desktop icon (20px) with Lucide fallback
                                    Item {
                                        id: iconSlot
                                        width: 20
                                        height: 20
                                        anchors.left: parent.left
                                        anchors.leftMargin: Theme.space3
                                        anchors.verticalCenter: parent.verticalCenter

                                        Image {
                                            id: desktopIcon
                                            anchors.fill: parent
                                            visible: rowItem.resolvedIcon.length > 0 && status === Image.Ready
                                            source: rowItem.resolvedIcon
                                            // Decode off the GUI thread and keep decoded icons between opens
                                            asynchronous: true
                                            cache: true
                                            sourceSize: Qt.size(
                                                Math.round(20 * (Screen.devicePixelRatio || 1)),
                                                Math.round(20 * (Screen.devicePixelRatio || 1))
                                            )
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                            mipmap: true
                                        }

                                        Icon {
                                            anchors.centerIn: parent
                                            visible: !desktopIcon.visible
                                            name: "layout-grid"
                                            size: 20
                                            color: rowItem.isSelected ? Theme.accent : Theme.textSecondary
                                        }
                                    }

                                    Column {
                                        anchors.left: iconSlot.right
                                        anchors.leftMargin: Theme.space3
                                        anchors.right: parent.right
                                        anchors.rightMargin: Theme.space3 + 32
                                        anchors.verticalCenter: parent.verticalCenter
                                        spacing: 1

                                        UiText {
                                            width: parent.width
                                            role: "body"
                                            text: rowItem.modelData ? rowItem.modelData.name : ""
                                            color: Theme.textPrimary
                                            font.weight: rowItem.isSelected ? Font.DemiBold : Font.Medium
                                            elide: Text.ElideRight
                                        }

                                        UiText {
                                            width: parent.width
                                            visible: Boolean(rowItem.modelData && rowItem.modelData.genericName)
                                            role: "caption"
                                            text: (rowItem.modelData && rowItem.modelData.genericName)
                                                ? rowItem.modelData.genericName
                                                : ""
                                            color: Theme.textMuted
                                            elide: Text.ElideRight
                                        }
                                    }
                                }

                                MouseArea {
                                    id: rowMouseArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: appList.currentIndex = rowItem.index
                                    onClicked: LauncherService.launch(rowItem.modelData)
                                }

                                // Star: adds the app to favorites (pinned to the bar) or takes it out
                                Rectangle {
                                    id: favButton
                                    anchors.right: parent.right
                                    anchors.rightMargin: Theme.space2
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 28
                                    height: 28
                                    radius: Theme.radiusControl
                                    color: favMouse.containsMouse ? Theme.accentSubtle : "transparent"
                                    visible: rowItem.isFavorite || rowItem.isSelected
                                    Accessible.role: Accessible.Button
                                    Accessible.name: rowItem.isFavorite ? Strings.launcherRemoveFavorite : Strings.launcherAddFavorite

                                    Icon {
                                        anchors.centerIn: parent
                                        name: rowItem.isFavorite ? "star-filled" : "star"
                                        size: 15
                                        color: (rowItem.isFavorite || favMouse.containsMouse) ? Theme.accent : Theme.textMuted
                                    }

                                    MouseArea {
                                        id: favMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: appList.currentIndex = rowItem.index
                                        onClicked: overlayWindow.toggleFavorite(rowItem.modelData)
                                    }

                                }
                            }
                        }

                        // Empty state
                        UiText {
                            anchors.centerIn: parent
                            visible: overlayWindow.filteredEntries.length === 0
                            role: "body"
                            text: Strings.launcherEmpty
                            color: Theme.textMuted
                        }
                    }
                }
            }
        }
    }
}
