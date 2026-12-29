import QtQuick
import QtQuick.Controls
import Quickshell
import "../../theme"
import "../../i18n"
import "../../services"
import "../ui"
import "tabs"
import "SettingsSearchIndex.js" as SearchIndex

// Persistent 840x600 Standalone Ceramic Bento Settings FloatingWindow (double-lazy Loader: 0 RAM/CPU when closed).
// Behaves as an independent desktop window (draggable via header, no compositor blur or dim_behind).
Item {
    id: settingsRoot

    readonly property bool isOpen: ControlCenterService.settingsOpen
    property bool closing: false

    Loader {
        id: settingsLoader

        readonly property bool isOpen: settingsRoot.isOpen

        active: settingsRoot.isOpen || settingsRoot.closing
        sourceComponent: settingsWindowComponent

        onIsOpenChanged: {
            if (isOpen) {
                settingsRoot.closing = false;
                SettingsService.refreshSystemInfo(false);
                if (item && item.playEnter) {
                    item.playEnter();
                }
            } else if (item && item.playExit) {
                settingsRoot.closing = true;
                item.playExit();
            }
        }
    }

    Component {
        id: settingsWindowComponent

        FloatingWindow {
            id: overlayWindow

            readonly property string activeTab: ControlCenterService.settingsTab
            property string searchQuery: ""
            property int searchSelectedIdx: 0
            property int prevTabIndex: 0
            property int tabSlideDir: 1
            readonly property bool isSearching: searchQuery.trim().length > 0
            readonly property var searchResults: isSearching ? SearchIndex.search(searchQuery, Strings.localeCode) : []
            readonly property bool isRecordingKeybind: Boolean(activeTabLoader.item && activeTabLoader.item.isRecordingKeybind)
                || SettingsService.recordingKeybind

            readonly property var navItems: [
                { key: "system",     label: Strings.settingsTabSystem,     icon: "info" },
                { key: "appearance", label: Strings.settingsTabAppearance, icon: "palette" },
                { key: "typography", label: Strings.settingsTabTypography, icon: "type" },
                { key: "display",    label: Strings.settingsTabDisplay,    icon: "monitor" },
                { key: "input",      label: Strings.settingsTabInput,      icon: "keyboard" },
                { key: "sound",      label: Strings.settingsTabSound,      icon: "volume-2" },
                { key: "power",      label: Strings.settingsTabPower,      icon: "power" },
                { key: "shell",      label: Strings.settingsTabShell,      icon: "panel-top" },
                { key: "shortcuts",  label: Strings.settingsTabShortcuts,  icon: "command" }
            ]

            function indexForTab(key) {
                for (let i = 0; i < navItems.length; ++i) {
                    if (navItems[i].key === key) {
                        return i;
                    }
                }
                return 0;
            }

            function titleForTab(key) {
                for (let i = 0; i < navItems.length; ++i) {
                    if (navItems[i].key === key) {
                        return navItems[i].label;
                    }
                }
                return Strings.settingsTabSystem;
            }

            function _findChildByObjectName(item, targetName) {
                if (!item || !targetName) {
                    return null;
                }
                if (item.objectName === targetName) {
                    return item;
                }
                const kids = item.children;
                if (!kids) {
                    return null;
                }
                for (let i = 0; i < kids.length; ++i) {
                    const found = _findChildByObjectName(kids[i], targetName);
                    if (found) {
                        return found;
                    }
                }
                return null;
            }

            function applyPendingHighlight() {
                const targetId = SettingsService.pendingHighlightId;
                if (!targetId || targetId.length === 0 || !activeTabLoader.item) {
                    return;
                }
                const node = _findChildByObjectName(activeTabLoader.item, targetId);
                if (!node) {
                    SettingsService.pendingHighlightId = "";
                    return;
                }
                const pt = node.mapToItem(activeTabLoader.item, 0, 0);
                const maxScroll = Math.max(0, tabFlickable.contentHeight - tabFlickable.height);
                tabFlickable.contentY = Math.max(0, Math.min(maxScroll, pt.y - 20));
                highlightOverlay.x = pt.x - 2;
                highlightOverlay.y = pt.y - 2;
                highlightOverlay.width = Math.min(activeTabLoader.width, node.width + 4);
                highlightOverlay.height = Math.max(24, node.height + 4);
                highlightPulseAnim.restart();
            }

            function jumpToResult(item) {
                if (!item) {
                    return;
                }
                searchField.text = "";
                searchQuery = "";
                searchSelectedIdx = 0;
                SettingsService.pendingHighlightId = item.id;
                if (ControlCenterService.settingsTab === item.tabId) {
                    Qt.callLater(applyPendingHighlight);
                } else {
                    ControlCenterService.settingsTab = item.tabId;
                }
                keyHandler.forceActiveFocus();
            }

            onSearchQueryChanged: searchSelectedIdx = 0

            onActiveTabChanged: {
                const nextIdx = indexForTab(activeTab);
                tabSlideDir = nextIdx >= prevTabIndex ? 1 : -1;
                prevTabIndex = nextIdx;
                tabFlickable.contentY = 0;
            }

            function playEnter() {
                exitAnim.stop();
                enterGate.arm();
                keyHandler.forceActiveFocus();
            }

            EnterGate {
                id: enterGate
                onReady: enterAnim.restart()
            }

            function playExit() {
                enterGate.stop();
                SettingsService.recordingKeybind = false;
                enterAnim.stop();
                exitAnim.restart();
            }

            Component.onCompleted: {
                prevTabIndex = indexForTab(activeTab);
                playEnter();
            }
            Component.onDestruction: SettingsService.recordingKeybind = false

            implicitWidth: 840
            implicitHeight: 600
            minimumSize: Qt.size(840, 600)
            maximumSize: Qt.size(840, 600)
            title: Strings.settingsTitle
            color: "transparent"
            visible: true

            onVisibleChanged: {
                if (!visible && settingsRoot.isOpen) {
                    SettingsService.recordingKeybind = false;
                    if (SettingsService.displayRevertPending) {
                        SettingsService.revertDisplayConfig();
                    }
                    ControlCenterService.closeSettings();
                }
            }

            Connections {
                target: SettingsService
                function onRecordingKeybindChanged() {
                    if (!SettingsService.recordingKeybind && settingsLoader.isOpen) {
                        keyHandler.forceActiveFocus();
                    }
                }
            }

            Item {
                id: keyHandler
                focus: true
                Keys.onPressed: function(event) {
                    if (!overlayWindow.isRecordingKeybind
                        && (event.modifiers & Qt.ControlModifier)
                        && event.key === Qt.Key_F) {
                        searchField.forceActiveFocus();
                        searchField.selectAll();
                        event.accepted = true;
                    }
                }
                Keys.onEscapePressed: function(event) {
                    if (overlayWindow.isRecordingKeybind) {
                        SettingsService.recordingKeybind = false;
                        event.accepted = true;
                    } else if (overlayWindow.isSearching) {
                        searchField.text = "";
                        event.accepted = true;
                    } else if (SettingsService.displayRevertPending) {
                        SettingsService.revertDisplayConfig();
                        event.accepted = true;
                    } else {
                        ControlCenterService.closeSettings();
                        event.accepted = true;
                    }
                }
            }

            CeramicWindowChrome {
                id: settingsShell
                anchors.fill: parent
                targetWindow: overlayWindow
                iconName: "kj-logo"
                showMaximize: false
                title: Strings.settingsTitle + " · " + (overlayWindow.isSearching
                    ? Strings.settingsSearchResultsTitle
                    : overlayWindow.titleForTab(overlayWindow.activeTab))
                onMinimizeRequested: Quickshell.execDetached(["umbriel", "msg", "window-minimize"])
                onCloseRequested: ControlCenterService.closeSettings()

                property real animY: -6
                transformOrigin: Item.Center
                transform: Translate { y: settingsShell.animY }
                scale: 0.96
                opacity: Theme.animBlurOpacityFloor

                ParallelAnimation {
                    id: enterAnim
                    NumberAnimation {
                        target: settingsShell; property: "scale"
                        from: 0.96; to: 1.0; duration: Theme.animPopoverIn
                        easing.type: Theme.motionLevel === "spring" ? Easing.OutBack : Easing.OutCubic
                        easing.overshoot: Theme.animSpringOvershoot
                    }
                    NumberAnimation {
                        target: settingsShell; property: "animY"
                        from: -6; to: 0; duration: Theme.animPopoverIn
                        easing.type: Theme.motionLevel === "spring" ? Easing.OutBack : Easing.OutCubic
                        easing.overshoot: Theme.animSpringOvershoot
                    }
                    NumberAnimation {
                        target: settingsShell; property: "opacity"
                        from: Theme.animBlurOpacityFloor; to: 1.0; duration: Math.round(120 * Theme.motionScale)
                        easing.type: Easing.OutCubic
                    }
                }

                ParallelAnimation {
                    id: exitAnim
                    onFinished: settingsRoot.closing = false
                    NumberAnimation {
                        target: settingsShell; property: "scale"
                        to: 0.96; duration: Theme.animPopoverOut; easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: settingsShell; property: "animY"
                        to: -4; duration: Theme.animPopoverOut; easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: settingsShell; property: "opacity"
                        to: 0.0; duration: Theme.animPopoverOut; easing.type: Easing.InCubic
                    }
                }

                MouseArea {
                    anchors.fill: parent
                }

                // Direct Ceramic Bento two-pane body on windowBezelBg (zero nested outer borders)
                Row {
                    anchors.fill: parent
                    spacing: Theme.bentoSpacing

                    // ========================================================
                    // LEFT SIDEBAR (196px, sits directly on ceramic bezel)
                    // ========================================================
                    Item {
                        id: sidebarCard
                        width: 196
                        height: parent.height

                        // Global setting search input
                        Rectangle {
                            id: searchBox
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.leftMargin: 3
                            anchors.rightMargin: 3
                            anchors.topMargin: 2
                            height: 28
                            radius: Theme.bentoRowRadius
                            color: Theme.surfaceSecondary
                            border.width: searchField.activeFocus ? 1.5 : Theme.borderWidth
                            border.color: searchField.activeFocus ? Theme.accent : Theme.railModuleBorder

                            Icon {
                                id: searchIco
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                name: "search"
                                size: 14
                                color: Theme.textMuted
                            }

                            UiText {
                                visible: searchField.text.length === 0
                                anchors.left: searchIco.right
                                anchors.leftMargin: 6
                                anchors.right: clearSearchBtn.visible ? clearSearchBtn.left : parent.right
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                role: "caption"
                                text: Strings.settingsSearchPlaceholder
                                color: Theme.textMuted
                                elide: Text.ElideRight
                            }

                            TextInput {
                                id: searchField
                                anchors.left: searchIco.right
                                anchors.leftMargin: 6
                                anchors.right: clearSearchBtn.visible ? clearSearchBtn.left : parent.right
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                enabled: !overlayWindow.isRecordingKeybind
                                renderType: Theme.fontRenderType
                                color: Theme.textPrimary
                                selectionColor: Theme.surfaceActive
                                selectedTextColor: Theme.textOnActive
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeXs
                                clip: true
                                onTextChanged: overlayWindow.searchQuery = text

                                Keys.onDownPressed: function(event) {
                                    if (overlayWindow.searchResults.length > 0) {
                                        overlayWindow.searchSelectedIdx = Math.min(
                                            overlayWindow.searchResults.length - 1,
                                            overlayWindow.searchSelectedIdx + 1
                                        );
                                        event.accepted = true;
                                    }
                                }
                                Keys.onUpPressed: function(event) {
                                    if (overlayWindow.searchResults.length > 0) {
                                        overlayWindow.searchSelectedIdx = Math.max(0, overlayWindow.searchSelectedIdx - 1);
                                        event.accepted = true;
                                    }
                                }
                                Keys.onReturnPressed: function(event) {
                                    if (overlayWindow.searchResults.length > 0) {
                                        overlayWindow.jumpToResult(overlayWindow.searchResults[overlayWindow.searchSelectedIdx]);
                                        event.accepted = true;
                                    }
                                }
                                Keys.onEnterPressed: function(event) {
                                    if (overlayWindow.searchResults.length > 0) {
                                        overlayWindow.jumpToResult(overlayWindow.searchResults[overlayWindow.searchSelectedIdx]);
                                        event.accepted = true;
                                    }
                                }
                                Keys.onEscapePressed: function(event) {
                                    if (overlayWindow.isRecordingKeybind) {
                                        SettingsService.recordingKeybind = false;
                                        event.accepted = true;
                                    } else if (text.length > 0) {
                                        text = "";
                                        event.accepted = true;
                                    } else if (SettingsService.displayRevertPending) {
                                        SettingsService.revertDisplayConfig();
                                        event.accepted = true;
                                    } else {
                                        ControlCenterService.closeSettings();
                                        event.accepted = true;
                                    }
                                }
                            }

                            Rectangle {
                                id: clearSearchBtn
                                visible: searchField.text.length > 0
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                width: 18
                                height: 18
                                radius: 4
                                color: "transparent"

                                StateOverlay {
                                    hovered: clearSearchMouse.containsMouse
                                    pressed: clearSearchMouse.pressed
                                }

                                Icon {
                                    anchors.centerIn: parent
                                    name: "x"
                                    size: 12
                                    color: Theme.textMuted
                                }

                                MouseArea {
                                    id: clearSearchMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        searchField.text = "";
                                        keyHandler.forceActiveFocus();
                                    }
                                }
                            }
                        }

                        // 7 navigable sections (always intact even while searching)
                        Item {
                            id: navContainer
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: searchBox.bottom
                            anchors.bottom: feedbackPill.top
                            anchors.leftMargin: 3
                            anchors.rightMargin: 3
                            anchors.topMargin: 10
                            anchors.bottomMargin: 8

                            readonly property int activeNavIndex: overlayWindow.indexForTab(overlayWindow.activeTab)
                            readonly property Item activeNavItem: (activeNavIndex >= 0 && activeNavIndex < navRepeater.count)
                                ? navRepeater.itemAt(activeNavIndex)
                                : null

                            Rectangle {
                                id: activeNavPill
                                property bool ready: false
                                width: parent.width
                                height: navContainer.activeNavItem ? navContainer.activeNavItem.height : 32
                                y: navContainer.activeNavItem ? navContainer.activeNavItem.y : 0
                                radius: Theme.bentoRowRadius
                                color: Theme.surfaceActive
                                border.width: Theme.borderWidth
                                border.color: Theme.borderActive
                                opacity: overlayWindow.isSearching ? 0.35 : 1.0

                                // Surgical 3px Coral active indicator bar
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 3
                                    height: 16
                                    radius: 1.5
                                    color: Theme.accent
                                }

                                Behavior on y {
                                    enabled: activeNavPill.ready && Theme.motionEnabled
                                    NumberAnimation {
                                        duration: Theme.animPillSlide
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                Behavior on opacity {
                                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                }

                                Component.onCompleted: {
                                    Qt.callLater(function() {
                                        activeNavPill.ready = true;
                                    });
                                }
                            }

                            Column {
                                anchors.fill: parent
                                spacing: 2

                                Repeater {
                                    id: navRepeater
                                    model: overlayWindow.navItems

                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool isActive: !overlayWindow.isSearching && overlayWindow.activeTab === modelData.key

                                        width: parent.width
                                        height: 32
                                        radius: Theme.bentoRowRadius
                                        color: "transparent"

                                        StateOverlay {
                                            hovered: navMouse.containsMouse
                                            pressed: navMouse.pressed
                                            activeSurface: isActive
                                        }

                                        Row {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 9
                                            anchors.right: parent.right
                                            anchors.rightMargin: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 8
                                            transform: Translate {
                                                x: (!isActive && navMouse.containsMouse && Theme.motionEnabled) ? 2 : 0
                                                Behavior on x {
                                                    NumberAnimation {
                                                        duration: Theme.motionEnabled ? Math.round(110 * Theme.motionScale) : 0
                                                        easing.type: Easing.OutCubic
                                                    }
                                                }
                                            }

                                            Icon {
                                                anchors.verticalCenter: parent.verticalCenter
                                                name: modelData.icon
                                                size: 16
                                                color: isActive ? Theme.accent : (navMouse.containsMouse ? Theme.textPrimary : Theme.textSecondary)
                                            }

                                            UiText {
                                                anchors.verticalCenter: parent.verticalCenter
                                                role: "body"
                                                font.weight: isActive ? Font.DemiBold : Font.Medium
                                                text: modelData.label
                                                color: Theme.textPrimary
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: navMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (overlayWindow.isSearching) {
                                                    searchField.text = "";
                                                }
                                                ControlCenterService.settingsTab = modelData.key;
                                                keyHandler.forceActiveFocus();
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Subtle keyboard navigation hints at rest (fades out cleanly while feedbackPill is visible)
                        Item {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: 5
                            anchors.rightMargin: 5
                            anchors.bottomMargin: 4
                            height: 22
                            opacity: SettingsService.feedbackVisible ? 0.0 : 0.85
                            visible: opacity > 0.01

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.motionEnabled ? Math.round(200 * Theme.motionScale) : 0
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Row {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "micro"
                                    font.weight: Font.DemiBold
                                    text: "Esc"
                                    color: Theme.textSecondary
                                }

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "micro"
                                    text: Strings.settingsHintClose
                                    color: Theme.textMuted
                                }
                            }

                            Row {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "micro"
                                    font.weight: Font.DemiBold
                                    text: "Ctrl+F"
                                    color: Theme.textSecondary
                                }

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "micro"
                                    text: Strings.settingsHintSearch
                                    color: Theme.textMuted
                                }
                            }
                        }

                        // Ephemeral semantic save/action feedback pill (opacity 0 at rest, 250ms anti-flash guard)
                        Rectangle {
                            id: feedbackPill
                            readonly property bool isSuccess: SettingsService.feedbackKind === "success"
                            readonly property bool isError: SettingsService.feedbackKind === "error"
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: 3
                            anchors.rightMargin: 3
                            anchors.bottomMargin: 2
                            height: 26
                            radius: Theme.bentoRowRadius
                            color: isError
                                ? Theme.dangerSubtle
                                : (isSuccess ? Theme.successSubtle : Theme.surfaceSecondary)
                            border.width: Theme.borderWidth
                            border.color: isError
                                ? Theme.dangerBorder
                                : (isSuccess ? Theme.successBorder : Theme.railModuleBorder)
                            opacity: SettingsService.feedbackVisible ? 1.0 : 0.0
                            visible: opacity > 0.01

                            transform: Translate {
                                y: SettingsService.feedbackVisible ? 0 : 4
                                Behavior on y {
                                    NumberAnimation {
                                        duration: Theme.motionEnabled ? Math.round(220 * Theme.motionScale) : 0
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.motionEnabled ? Math.round(220 * Theme.motionScale) : 0
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                Icon {
                                    visible: feedbackPill.isSuccess || feedbackPill.isError
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: feedbackPill.isError ? "alert-circle" : "check"
                                    size: 14
                                    color: feedbackPill.isError ? Theme.danger : Theme.success
                                }

                                Rectangle {
                                    visible: !feedbackPill.isSuccess && !feedbackPill.isError
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: Theme.warning
                                }

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 20
                                    role: "micro"
                                    font.weight: feedbackPill.isSuccess || feedbackPill.isError ? Font.Medium : Font.Normal
                                    text: SettingsService.feedbackText
                                    color: feedbackPill.isError
                                        ? Theme.danger
                                        : (feedbackPill.isSuccess ? Theme.success : Theme.textSecondary)
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }

                    // ========================================================
                    // RIGHT CONTENT PANEL (flex: 1, lazy single-tab Loader + Global Search)
                    // ========================================================
                    Item {
                        width: parent.width - sidebarCard.width - Theme.bentoSpacing
                        height: parent.height

                            // Global Search Results view (shown while searchQuery is non-empty)
                            Rectangle {
                                visible: overlayWindow.isSearching
                                anchors.fill: parent
                                radius: Theme.bentoCardRadius
                                color: Theme.railModuleBg
                                border.width: Theme.borderWidth
                                border.color: Theme.railModuleBorder

                                ListView {
                                    id: searchListView
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    clip: true
                                    spacing: 3
                                    boundsBehavior: Flickable.StopAtBounds
                                    model: overlayWindow.searchResults
                                    currentIndex: overlayWindow.searchSelectedIdx

                                    readonly property bool scrollable: contentHeight > height + 2

                                    ScrollBar.vertical: ScrollBar {
                                        policy: searchListView.scrollable ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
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
                                        required property var modelData
                                        required property int index
                                        readonly property bool isSel: index === overlayWindow.searchSelectedIdx

                                        width: searchListView.width - (searchListView.scrollable ? 8 : 0)
                                        height: 46
                                        radius: Theme.bentoRowRadius
                                        color: isSel ? Theme.surfaceSecondary : "transparent"
                                        border.width: isSel ? Theme.borderWidth : 0
                                        border.color: Theme.borderHover

                                        StateOverlay {
                                            hovered: srMouse.containsMouse
                                            pressed: srMouse.pressed
                                        }

                                        Column {
                                            anchors.left: parent.left
                                            anchors.leftMargin: 10
                                            anchors.right: srArrow.left
                                            anchors.rightMargin: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 1

                                            UiText {
                                                width: parent.width
                                                role: "body"
                                                font.weight: Font.DemiBold
                                                text: modelData.tabLabel + " · " + modelData.title
                                                color: Theme.textPrimary
                                                elide: Text.ElideRight
                                            }

                                            UiText {
                                                width: parent.width
                                                role: "micro"
                                                text: modelData.description
                                                color: Theme.textMuted
                                                elide: Text.ElideRight
                                            }
                                        }

                                        Icon {
                                            id: srArrow
                                            anchors.right: parent.right
                                            anchors.rightMargin: 10
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: "chevron-right"
                                            size: 14
                                            color: Theme.textMuted
                                        }

                                        MouseArea {
                                            id: srMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: overlayWindow.searchSelectedIdx = index
                                            onClicked: overlayWindow.jumpToResult(modelData)
                                        }
                                    }

                                    UiText {
                                        visible: overlayWindow.searchResults.length === 0
                                        anchors.centerIn: parent
                                        role: "body"
                                        text: Strings.settingsSearchEmptyPrefix + " \"" + overlayWindow.searchQuery.trim() + "\""
                                        color: Theme.textMuted
                                    }
                                }
                            }

                                // Scrollable tab container with inner lazy Loader + ceramic ScrollBar
                                Flickable {
                                    id: tabFlickable
                                    visible: !overlayWindow.isSearching
                                    anchors.fill: parent
                                    readonly property bool needsScroll: contentHeight > height + 2
                                    contentWidth: width - (needsScroll ? 10 : 0)
                                    contentHeight: activeTabLoader.implicitHeight + 2
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds

                                onContentHeightChanged: {
                                    if (contentY > Math.max(0, contentHeight - height)) {
                                        contentY = 0;
                                    }
                                }

                                ScrollBar.vertical: ScrollBar {
                                    id: ceramicScrollBar
                                    policy: tabFlickable.needsScroll ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                                    width: 8
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    anchors.right: parent.right
                                    background: Item {}
                                    contentItem: Rectangle {
                                        implicitWidth: ceramicScrollBar.hovered || ceramicScrollBar.pressed ? 6 : 4
                                        radius: 3
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        color: Theme.textMuted
                                        opacity: ceramicScrollBar.pressed ? 0.65 : (ceramicScrollBar.hovered ? 0.48 : 0.28)

                                        Behavior on implicitWidth {
                                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                        }
                                        Behavior on opacity {
                                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                        }
                                    }
                                }

                                Loader {
                                    id: activeTabLoader
                                    width: tabFlickable.contentWidth
                                    property real slideY: 0
                                    transform: Translate { y: activeTabLoader.slideY }
                                    sourceComponent: {
                                        const t = overlayWindow.activeTab;
                                        if (t === "system") return systemTabComp;
                                        if (t === "appearance") return appearanceTabComp;
                                        if (t === "typography") return typographyTabComp;
                                        if (t === "display") return displayTabComp;
                                        if (t === "input") return inputTabComp;
                                        if (t === "sound") return soundTabComp;
                                        if (t === "power") return powerTabComp;
                                        if (t === "shell") return shellTabComp;
                                        return shortcutsTabComp;
                                    }
                                    onLoaded: {
                                        tabEnterAnim.stop();
                                        tabEnterAnim.restart();
                                        if (SettingsService.pendingHighlightId.length > 0) {
                                            Qt.callLater(overlayWindow.applyPendingHighlight);
                                        }
                                    }

                                    ParallelAnimation {
                                        id: tabEnterAnim
                                        NumberAnimation {
                                            target: activeTabLoader; property: "opacity"
                                            from: Theme.motionEnabled ? 0.0 : 1.0; to: 1.0
                                            duration: Theme.animTabSwitch; easing.type: Easing.OutCubic
                                        }
                                        NumberAnimation {
                                            target: activeTabLoader; property: "slideY"
                                            from: overlayWindow.tabSlideDir * Theme.animTabSlide; to: 0
                                            duration: Theme.animTabSwitch; easing.type: Easing.OutCubic
                                        }
                                    }
                                }

                                // Temporary ceramic highlight pulse when jumping from global search (~900ms)
                                Rectangle {
                                    id: highlightOverlay
                                    visible: opacity > 0.01
                                    opacity: 0.0
                                    radius: Theme.radiusControl
                                    color: Theme.accentSubtle
                                    border.width: 1
                                    border.color: Theme.accentBorder
                                    z: 20

                                    SequentialAnimation {
                                        id: highlightPulseAnim
                                        NumberAnimation {
                                            target: highlightOverlay; property: "opacity"
                                            from: 0.0; to: 1.0; duration: Theme.motionEnabled ? 180 : 0
                                            easing.type: Easing.OutCubic
                                        }
                                        NumberAnimation {
                                            target: highlightOverlay; property: "opacity"
                                            from: 1.0; to: 0.0; duration: Theme.motionEnabled ? 720 : 0
                                            easing.type: Easing.OutCubic
                                        }
                                        ScriptAction {
                                            script: SettingsService.pendingHighlightId = ""
                                        }
                                    }
                                }
                            }

                            // Proportional top scroll fade driven directly by contentY (0ms delay at rest, 180Hz smooth)
                            Rectangle {
                                visible: !overlayWindow.isSearching && tabFlickable.needsScroll && opacity > 0.005
                                opacity: Math.min(1.0, Math.max(0.0, tabFlickable.contentY / 18.0))
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.top: parent.top
                                height: 20
                                gradient: Gradient {
                                    GradientStop {
                                        position: 0.0
                                        color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.94)
                                    }
                                    GradientStop {
                                        position: 0.5
                                        color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.48)
                                    }
                                    GradientStop {
                                        position: 1.0
                                        color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.0)
                                    }
                                }
                            }

                            // Proportional bottom scroll fade driven directly by remaining scroll distance
                            Rectangle {
                                readonly property real remainingY: tabFlickable.contentHeight - tabFlickable.height - tabFlickable.contentY
                                visible: !overlayWindow.isSearching && tabFlickable.needsScroll && opacity > 0.005
                                opacity: Math.min(1.0, Math.max(0.0, remainingY / 18.0))
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.bottom: parent.bottom
                                height: 20
                                gradient: Gradient {
                                    GradientStop {
                                        position: 0.0
                                        color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.0)
                                    }
                                    GradientStop {
                                        position: 0.5
                                        color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.48)
                                    }
                                    GradientStop {
                                        position: 1.0
                                        color: Qt.rgba(Theme.surfaceBase.r, Theme.surfaceBase.g, Theme.surfaceBase.b, 0.94)
                                    }
                                }
                            }
                    }
                }
            }

            Component {
                id: systemTabComp
                SystemTab {}
            }

            Component {
                id: appearanceTabComp
                AppearanceTab {}
            }

            Component {
                id: typographyTabComp
                TypographyTab {}
            }

            Component {
                id: displayTabComp
                DisplayTab {}
            }

            Component {
                id: inputTabComp
                InputTab {}
            }

            Component {
                id: soundTabComp
                SoundTab {}
            }

            Component {
                id: powerTabComp
                PowerTab {}
            }

            Component {
                id: shellTabComp
                ShellWeatherTab {}
            }

            Component {
                id: shortcutsTabComp
                ShortcutsTab {}
            }
        }
    }
}
