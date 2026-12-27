import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../i18n"
import "../../../services"
import "../../ui"
import ".."

Column {
    id: root

    width: parent ? parent.width : 0
    spacing: Theme.bentoSpacing

    Component.onCompleted: SettingsService.refreshInstalledThemes()

    // ========================================================================
    // Card 1: Theme visual cards + Kinetics segmented control
    // ========================================================================
    BentoCard {
        pad: 10
        spacing: Theme.space2

        UiText {
            role: "micro"
            font.weight: Font.DemiBold
            text: Strings.settingsSectionThemeMotion.toUpperCase()
            color: Theme.textMuted
        }

        GridLayout {
            objectName: "app-theme"
            width: parent.width
            columns: 2
            columnSpacing: Theme.space2

            // Light theme card
            Rectangle {
                id: lightThemeCard
                Layout.fillWidth: true
                Layout.preferredHeight: 82
                radius: Theme.radiusControl
                color: Theme.surfaceSecondary
                border.width: !Theme.isDark ? 2 : Theme.borderWidth
                border.color: !Theme.isDark
                    ? Theme.accent
                    : (lightCardMouse.containsMouse ? Theme.borderHover : Theme.railModuleBorder)

                Behavior on border.color {
                    ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                }

                StateOverlay {
                    hovered: lightCardMouse.containsMouse
                    pressed: lightCardMouse.pressed
                }

                transformOrigin: Item.Center
                scale: lightCardMouse.pressed ? Theme.pressScaleCard : 1.0
                Behavior on scale {
                    NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6

                    Rectangle {
                        width: parent.width
                        height: 44
                        radius: Theme.bentoRowRadius
                        color: Theme.gray100
                        border.width: 1
                        border.color: Theme.gray300

                        Rectangle {
                            anchors.top: parent.top
                            anchors.topMargin: 5
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width * 0.56
                            height: 10
                            radius: 4
                            color: Theme.gray50
                            border.width: 1
                            border.color: Theme.gray400
                        }

                        Row {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 5
                            height: 18
                            spacing: 4

                            Rectangle {
                                width: (parent.width - 4) / 2
                                height: parent.height
                                radius: 2
                                color: Theme.gray50
                                border.width: 1
                                border.color: Theme.gray300
                            }
                            Rectangle {
                                width: (parent.width - 4) / 2
                                height: parent.height
                                radius: 2
                                color: Theme.gray50
                                border.width: 1
                                border.color: Theme.gray300
                            }
                        }
                    }

                    Item {
                        width: parent.width
                        height: 16

                        UiText {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            role: "body"
                            font.weight: !Theme.isDark ? Font.DemiBold : Font.Medium
                            text: Strings.themeLight
                            color: Theme.textPrimary
                        }

                        UiText {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            role: "micro"
                            text: "#F7F7F7"
                            color: Theme.textMuted
                        }
                    }
                }

                MouseArea {
                    id: lightCardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SettingsService.setThemeMode("light")
                }
            }

            // Dark theme card
            Rectangle {
                id: darkThemeCard
                Layout.fillWidth: true
                Layout.preferredHeight: 82
                radius: Theme.radiusControl
                color: Theme.surfaceSecondary
                border.width: Theme.isDark ? 2 : Theme.borderWidth
                border.color: Theme.isDark
                    ? Theme.accent
                    : (darkCardMouse.containsMouse ? Theme.borderHover : Theme.railModuleBorder)

                Behavior on border.color {
                    ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                }

                StateOverlay {
                    hovered: darkCardMouse.containsMouse
                    pressed: darkCardMouse.pressed
                }

                transformOrigin: Item.Center
                scale: darkCardMouse.pressed ? Theme.pressScaleCard : 1.0
                Behavior on scale {
                    NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                }

                Column {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6

                    Rectangle {
                        width: parent.width
                        height: 44
                        radius: Theme.bentoRowRadius
                        color: Theme.gray800
                        border.width: 1
                        border.color: Theme.gray600

                        Rectangle {
                            anchors.top: parent.top
                            anchors.topMargin: 5
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width * 0.56
                            height: 10
                            radius: 4
                            color: Theme.gray700
                            border.width: 1
                            border.color: Theme.gray500
                        }

                        Row {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 5
                            height: 18
                            spacing: 4

                            Rectangle {
                                width: (parent.width - 4) / 2
                                height: parent.height
                                radius: 2
                                color: Theme.gray700
                                border.width: 1
                                border.color: Theme.gray600
                            }
                            Rectangle {
                                width: (parent.width - 4) / 2
                                height: parent.height
                                radius: 2
                                color: Theme.gray700
                                border.width: 1
                                border.color: Theme.gray600
                            }
                        }
                    }

                    Item {
                        width: parent.width
                        height: 16

                        UiText {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            role: "body"
                            font.weight: Theme.isDark ? Font.DemiBold : Font.Medium
                            text: Strings.themeDark
                            color: Theme.textPrimary
                        }

                        UiText {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            role: "micro"
                            text: "#141414"
                            color: Theme.textMuted
                        }
                    }
                }

                MouseArea {
                    id: darkCardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SettingsService.setThemeMode("dark")
                }
            }
        }

        // Motion level segmented control
        SettingsRow {
            objectName: "app-motion"
            showDivider: true
            title: Strings.settingsMotionLabel
            description: Strings.settingsMotionDesc

            SegmentedControl {
                model: [
                    { value: "spring", label: Strings.settingsMotionSpring },
                    { value: "reduced", label: Strings.settingsMotionReduced },
                    { value: "off", label: Strings.settingsMotionOff }
                ]
                currentValue: SettingsService.motionLevel
                textRole: "caption"
                horizontalPad: 7
                onSelected: function(val) { SettingsService.setMotionLevel(val); }
            }
        }
    }

    // ========================================================================
    // Card 2: GTK3/GTK4 themes + Cursor + Monochrome Preview
    // ========================================================================
    BentoCard {
        pad: 10
        spacing: Theme.space2

        UiText {
            role: "micro"
            font.weight: Font.DemiBold
            text: Strings.settingsSectionGtk.toUpperCase()
            color: Theme.textMuted
        }

        // GTK Theme selector
        Column {
            objectName: "app-gtk"
            width: parent.width
            spacing: 6

            UiText {
                role: "body"
                text: Strings.settingsGtkThemeLabel
                color: Theme.textPrimary
            }

            UiText {
                role: "micro"
                text: Strings.settingsGtkThemeDesc + " (prefer-" + Theme.mode + ")"
                color: Theme.textMuted
            }

            Flow {
                width: parent.width
                spacing: 4

                Repeater {
                    model: SettingsService.installedGtkThemes

                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool active: SettingsService.gtkTheme === modelData
                        height: 24
                        implicitWidth: gtkChipTxt.implicitWidth + 14
                        radius: Theme.bentoRowRadius
                        color: active ? Theme.surfaceActive : Theme.surfaceSecondary

                        StateOverlay {
                            hovered: gtkChipMouse.containsMouse
                            pressed: gtkChipMouse.pressed
                            activeSurface: active
                        }
                        border.width: Theme.borderWidth
                        border.color: active ? Theme.borderActive : Theme.railModuleBorder

                        UiText {
                            id: gtkChipTxt
                            anchors.centerIn: parent
                            role: "caption"
                            font.weight: active ? Font.DemiBold : Font.Medium
                            text: modelData
                            color: active ? Theme.textOnActive : Theme.textPrimary
                        }

                        MouseArea {
                            id: gtkChipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SettingsService.setGtkTheme(modelData)
                        }
                    }
                }
            }
        }

        // Cursor theme selector
        Column {
            objectName: "app-cursor"
            width: parent.width
            spacing: 6

            Rectangle {
                width: parent.width
                height: Theme.borderWidth
                color: Theme.railModuleBorder
            }

            UiText {
                role: "body"
                text: Strings.settingsCursorPackLabel
                color: Theme.textPrimary
            }

            Flow {
                width: parent.width
                spacing: 4

                Repeater {
                    model: SettingsService.installedCursorThemes

                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool active: SettingsService.cursorPack === modelData
                        height: 24
                        implicitWidth: curChipTxt.implicitWidth + 14
                        radius: Theme.bentoRowRadius
                        color: active ? Theme.surfaceActive : Theme.surfaceSecondary

                        StateOverlay {
                            hovered: curChipMouse.containsMouse
                            pressed: curChipMouse.pressed
                            activeSurface: active
                        }
                        border.width: Theme.borderWidth
                        border.color: active ? Theme.borderActive : Theme.railModuleBorder

                        UiText {
                            id: curChipTxt
                            anchors.centerIn: parent
                            role: "caption"
                            font.weight: active ? Font.DemiBold : Font.Medium
                            text: modelData
                            color: active ? Theme.textOnActive : Theme.textPrimary
                        }

                        MouseArea {
                            id: curChipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SettingsService.setCursor(modelData, SettingsService.cursorSize)
                        }
                    }
                }
            }
        }

        // Cursor size (24px | 32px)
        SettingsRow {
            showDivider: true
            title: Strings.settingsCursorSizeLabel

            SegmentedControl {
                model: [
                    { value: 24, label: "24 px" },
                    { value: 32, label: "32 px" }
                ]
                currentValue: SettingsService.cursorSize
                textRole: "caption"
                tabular: true
                horizontalPad: 7
                onSelected: function(val) { SettingsService.setCursor(SettingsService.cursorPack, val); }
            }
        }

        // Qt5 / Qt6 synchronization (qt6ct + Ceramic Coral palette)
        SettingsRow {
            objectName: "app-qt"
            showDivider: true
            title: Strings.settingsQtSyncLabel
            description: SettingsService.qt6ctInstalled
                ? (Theme.isDark ? "kj-ceramic-coral-dark.conf" : "kj-ceramic-coral-light.conf")
                : Strings.settingsQtInactive

            CeramicSwitch {
                checked: SettingsService.qtSyncEnabled
                interactive: SettingsService.qt6ctInstalled
                opacity: SettingsService.qt6ctInstalled ? 1.0 : 0.45
                onToggled: function(nextVal) {
                    SettingsService.setQtSyncEnabled(nextVal);
                }
            }
        }

        // Qt widget style (Fusion | Breeze if installed)
        SettingsRow {
            visible: SettingsService.qt6ctInstalled
            showDivider: true
            title: Strings.settingsQtStyleLabel

            SegmentedControl {
                model: SettingsService.availableQtStyles
                currentValue: SettingsService.qtStyle
                textRole: "caption"
                horizontalPad: 7
                onSelected: function(val) { SettingsService.setQtStyle(val); }
            }
        }

        // Defensive warning banner when qt6ct is not installed or QT_QPA_PLATFORMTHEME is unset
        Rectangle {
            visible: !SettingsService.qt6ctInstalled || !SettingsService.qtPlatformThemeConfigured
            width: parent.width
            implicitHeight: qtWarnRow.implicitHeight + 12
            radius: Theme.radiusControl
            color: Theme.warningSubtle
            border.width: Theme.borderWidth
            border.color: Theme.warningBorder

            Row {
                id: qtWarnRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 8
                spacing: 8

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "alert-triangle"
                    size: 14
                    color: Theme.warning
                }

                UiText {
                    width: parent.width - 22
                    role: "micro"
                    text: !SettingsService.qt6ctInstalled
                        ? Strings.settingsQtMissingBanner
                        : Strings.settingsQtEnvHint
                    color: Theme.warning
                    wrapMode: Text.WordWrap
                }
            }
        }

        // Monochrome GTK & Qt preview box
        Rectangle {
            width: parent.width
            height: 44
            radius: Theme.radiusControl
            color: Theme.surfaceSecondary
            border.width: Theme.borderWidth
            border.color: Theme.railModuleBorder

            Column {
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.right: prevBtns.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                UiText {
                    width: parent.width
                    role: "caption"
                    font.weight: Font.DemiBold
                    text: Strings.settingsPreviewTitle + " · " + SettingsService.gtkTheme
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                }

                UiText {
                    width: parent.width
                    role: "micro"
                    tabular: true
                    text: {
                        const qtInfo = (SettingsService.qt6ctInstalled && SettingsService.qtSyncEnabled)
                            ? ("Qt " + SettingsService.qtStyle + " (" + (Theme.isDark ? Strings.themeDark : Strings.themeLight) + ")")
                            : Strings.settingsQtInactive;
                        return SettingsService.cursorPack + " " + SettingsService.cursorSize + " px · " + qtInfo;
                    }
                    color: Theme.textMuted
                    elide: Text.ElideRight
                }
            }

            Row {
                id: prevBtns
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                ActionButton {
                    size: "small"
                    text: Strings.settingsPreviewSecondary
                }

                ActionButton {
                    size: "small"
                    variant: "primary"
                    text: Strings.settingsPreviewPrimary
                }
            }
        }
    }
}
