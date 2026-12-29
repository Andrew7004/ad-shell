import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../i18n"
import "../services"
import "ui"

// GNOME / Plasma-style Alt+Tab MRU Window Switcher (Ceramic Bento, lazy-loaded, 0% idle CPU)
// Unmounts immediately on close so Umbriel releases WlrKeyboardFocus.Exclusive before post-unmap focus commit.
Loader {
    id: switcherLoader

    active: SwitcherService.open

    sourceComponent: Component {
        PanelWindow {
            id: overlayWindow

            readonly property real dpr: (Screen.devicePixelRatio && Screen.devicePixelRatio > 0)
                ? Screen.devicePixelRatio
                : 1.0
            readonly property int maxStripWidth: Math.max(
                240,
                Math.floor(((screen && screen.width > 0) ? screen.width : 1920) * 0.75) - 24
            )
            readonly property var selectedItem: {
                const list = SwitcherService.items || [];
                const idx = SwitcherService.selectedIndex;
                return (idx >= 0 && idx < list.length) ? list[idx] : null;
            }
            readonly property string footerText: {
                const it = selectedItem;
                if (!it) {
                    return "";
                }
                const app = (it.appName || "").trim();
                const title = (it.title || "").trim();
                if (app.length > 0 && title.length > 0 && title.toLowerCase() !== app.toLowerCase()) {
                    return app + " · " + title;
                }
                return app.length > 0 ? app : title;
            }

            property real animOpacity: 0.0
            property real animY: 6

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "kj-switcher"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: SwitcherService.open
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None
            color: "transparent"

            function playEnter() {
                if (!Theme.motionEnabled) {
                    animOpacity = 1.0;
                    animY = 0;
                } else {
                    animOpacity = 0.0;
                    animY = 6;
                    enterGate.arm();
                }
                keyScope.forceActiveFocus();
            }

            EnterGate {
                id: enterGate
                onReady: enterAnim.restart()
            }

            Component.onCompleted: {
                if (SwitcherService.open) {
                    playEnter();
                }
            }

            ParallelAnimation {
                id: enterAnim
                NumberAnimation {
                    target: overlayWindow
                    property: "animOpacity"
                    to: 1.0
                    duration: Theme.motionLevel === "reduced" ? 75 : 120
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: overlayWindow
                    property: "animY"
                    to: 0
                    duration: Theme.motionLevel === "reduced" ? 75 : 120
                    easing.type: Easing.OutCubic
                }
            }

            // Click outside card cancels cleanly
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onClicked: SwitcherService.cancel()
            }

            FocusScope {
                id: keyScope
                anchors.fill: parent
                focus: true

                Keys.onPressed: function(event) {
                    if (!SwitcherService.open) {
                        return;
                    }
                    if (event.key === Qt.Key_Tab) {
                        if (event.modifiers & Qt.ShiftModifier) {
                            SwitcherService.prev();
                        } else {
                            SwitcherService.next();
                        }
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_Backtab) {
                        SwitcherService.prev();
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_Right) {
                        SwitcherService.next();
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_Left) {
                        SwitcherService.prev();
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        SwitcherService.confirm();
                        event.accepted = true;
                        return;
                    }
                    if (event.key === Qt.Key_Escape) {
                        SwitcherService.cancel();
                        event.accepted = true;
                    }
                }

                Keys.onReleased: function(event) {
                    if (!SwitcherService.open) {
                        return;
                    }
                    if (event.key === Qt.Key_Alt || event.key === Qt.Key_AltGr || event.key === Qt.Key_Meta) {
                        SwitcherService.confirm();
                        event.accepted = true;
                    }
                }

                // Centered Ceramic Coral Switcher Card (concentric 16px outer / 10px cards)
                SurfaceCard {
                    id: switcherCard
                    bento: true
                    anchors.centerIn: parent
                    width: Math.min(cardCol.implicitWidth + 16, overlayWindow.maxStripWidth + 16)
                    height: cardCol.implicitHeight + 16
                    radius: Theme.radiusPanel
                    opacity: overlayWindow.animOpacity
                    transform: Translate { y: overlayWindow.animY }

                    // Prevent clicks on the card background from cancelling
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {}
                    }

                    Column {
                        id: cardCol
                        anchors.centerIn: parent
                        spacing: 8

                        // Horizontal scrollable tile strip (2px vertical breathing room prevents border clipping)
                        Flickable {
                            id: tileFlick
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(tileRow.implicitWidth + 4, overlayWindow.maxStripWidth)
                            height: 112
                            contentWidth: tileRow.implicitWidth + 4
                            contentHeight: 112
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            flickableDirection: Flickable.HorizontalFlick

                            function ensureSelectedVisible() {
                                const idx = SwitcherService.selectedIndex;
                                if (idx < 0 || idx >= tileRepeater.count) {
                                    return;
                                }
                                const it = tileRepeater.itemAt(idx);
                                if (!it) {
                                    return;
                                }
                                const maxScroll = Math.max(0, contentWidth - width);
                                if (maxScroll <= 0) {
                                    contentX = 0;
                                    return;
                                }
                                const itemLeft = it.x;
                                const itemRight = it.x + it.width;
                                if (itemLeft < contentX + 12) {
                                    contentX = Math.max(0, itemLeft - 12);
                                } else if (itemRight > contentX + width - 12) {
                                    contentX = Math.min(maxScroll, itemRight - width + 12);
                                }
                            }

                            Behavior on contentX {
                                enabled: Theme.motionEnabled
                                NumberAnimation { duration: Theme.animPillSlide; easing.type: Easing.OutCubic }
                            }

                            Connections {
                                target: SwitcherService
                                function onSelectedIndexChanged() {
                                    tileFlick.ensureSelectedVisible();
                                }
                                function onItemsChanged() {
                                    Qt.callLater(tileFlick.ensureSelectedVisible);
                                }
                            }

                            Row {
                                id: tileRow
                                x: 2
                                y: 2
                                spacing: 6
                                height: 108

                                Repeater {
                                    id: tileRepeater
                                    model: SwitcherService.items

                                    delegate: Item {
                                        id: tileItem
                                        required property var modelData
                                        required property int index

                                        readonly property bool isSelected: index === SwitcherService.selectedIndex
                                        readonly property bool isMinimized: Boolean(modelData && modelData.minimized)
                                        readonly property string appLabel: modelData
                                            ? (modelData.appName || modelData.title || "")
                                            : ""

                                        width: 112
                                        height: 108

                                        // Consistent resting bento card underneath (never clips the sliding Coral overlay)
                                        Rectangle {
                                            anchors.fill: parent
                                            radius: Theme.bentoCardRadius
                                            color: Theme.railModuleBg
                                            border.width: Theme.borderWidth
                                            border.color: tileItem.isSelected
                                                ? "transparent"
                                                : (tileMouse.containsMouse ? Theme.borderHover : Theme.railModuleBorder)

                                            StateOverlay {
                                                hovered: !tileItem.isSelected && tileMouse.containsMouse
                                                pressed: tileMouse.pressed
                                            }
                                        }

                                        Column {
                                            anchors.centerIn: parent
                                            width: parent.width - 14
                                            spacing: 6

                                            // App icon (44px DPR-aware)
                                            Item {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: 44
                                                height: 44
                                                opacity: tileItem.isMinimized ? 0.62 : 1.0

                                                Image {
                                                    id: tileAppImg
                                                    anchors.fill: parent
                                                    visible: Boolean(tileItem.modelData && tileItem.modelData.iconPath) && status === Image.Ready
                                                    source: (tileItem.modelData && tileItem.modelData.iconPath)
                                                        ? tileItem.modelData.iconPath
                                                        : ""
                                                    sourceSize: Qt.size(Math.round(44 * overlayWindow.dpr), Math.round(44 * overlayWindow.dpr))
                                                    fillMode: Image.PreserveAspectFit
                                                    smooth: true
                                                    mipmap: overlayWindow.dpr !== Math.round(overlayWindow.dpr)
                                                }

                                                Icon {
                                                    anchors.centerIn: parent
                                                    visible: !tileAppImg.visible
                                                    name: (tileItem.modelData && tileItem.modelData.svgIcon)
                                                        ? tileItem.modelData.svgIcon
                                                        : "layout-grid"
                                                    size: 36
                                                    color: tileItem.isSelected ? Theme.accent : Theme.textPrimary
                                                }
                                            }

                                            // App name
                                            UiText {
                                                width: parent.width
                                                horizontalAlignment: Text.AlignHCenter
                                                role: "caption"
                                                font.weight: tileItem.isSelected ? Font.DemiBold : Font.Medium
                                                text: tileItem.appLabel
                                                color: tileItem.isSelected
                                                    ? Theme.textPrimary
                                                    : (tileItem.isMinimized ? Theme.textMuted : Theme.textPrimary)
                                                elide: Text.ElideRight
                                            }

                                            // High-contrast minimized badge (clean in both Light and Dark Mode)
                                            Rectangle {
                                                visible: tileItem.isMinimized
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                height: 17
                                                width: minTxt.implicitWidth + 10
                                                radius: 4
                                                color: tileItem.isSelected ? Theme.railModuleBg : Theme.surfaceSecondary
                                                border.width: Theme.borderWidth
                                                border.color: tileItem.isSelected ? Theme.accentBorder : Theme.borderSubtle

                                                UiText {
                                                    id: minTxt
                                                    anchors.centerIn: parent
                                                    role: "micro"
                                                    font.weight: Font.Medium
                                                    text: Strings.switcherMinimized
                                                    color: tileItem.isSelected ? Theme.accent : Theme.textSecondary
                                                }
                                            }
                                        }

                                        MouseArea {
                                            id: tileMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: {
                                                if (SwitcherService.open) {
                                                    SwitcherService.selectedIndex = tileItem.index;
                                                }
                                            }
                                            onClicked: SwitcherService.confirmIndex(tileItem.index)
                                        }
                                    }
                                }
                            }

                            // Sliding Coral selection frame ABOVE tiles so rapid switching is never clipped by neighbor cards
                            Rectangle {
                                id: activeTilePill
                                z: 10
                                property bool ready: false
                                readonly property Item targetItem: (SwitcherService.selectedIndex >= 0
                                    && SwitcherService.selectedIndex < tileRepeater.count)
                                    ? tileRepeater.itemAt(SwitcherService.selectedIndex)
                                    : null

                                visible: Boolean(targetItem)
                                x: targetItem ? (tileRow.x + targetItem.x) : tileRow.x
                                y: tileRow.y
                                width: targetItem ? targetItem.width : 112
                                height: 108
                                radius: Theme.bentoCardRadius
                                color: Theme.accentSubtle
                                border.width: 1.5
                                border.color: Theme.accent

                                Behavior on x {
                                    enabled: activeTilePill.ready && Theme.motionEnabled
                                    NumberAnimation {
                                        duration: Theme.motionLevel === "reduced" ? 70 : 115
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                Component.onCompleted: {
                                    Qt.callLater(function() {
                                        activeTilePill.ready = true;
                                        tileFlick.ensureSelectedVisible();
                                    });
                                }
                            }
                        }

                        // Subtle divider + full selected window title footer
                        Rectangle {
                            visible: overlayWindow.footerText.length > 0
                            width: Math.max(tileFlick.width, 200)
                            height: 1
                            color: Theme.borderHairline
                        }

                        UiText {
                            visible: overlayWindow.footerText.length > 0
                            width: Math.max(tileFlick.width, 200)
                            horizontalAlignment: Text.AlignHCenter
                            role: "caption"
                            text: overlayWindow.footerText
                            color: Theme.textSecondary
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
