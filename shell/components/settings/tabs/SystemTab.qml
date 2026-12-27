import QtQuick
import QtQuick.Layouts
import "../../../theme"
import "../../../i18n"
import "../../../services"
import "../../ui"

// Hardware-focused System tab: compact dual-emblem Hero + direct 2x3 Bento hardware grid (no double nesting).
Column {
    id: root

    width: parent ? parent.width : 0
    spacing: 10

    Component.onCompleted: SettingsService.refreshSystemInfo(false)

    // ========================================================================
    // Compact Horizontal Hero: kj | Distro + OS/Umbriel/Kernel + Copy Specs
    // ========================================================================
    BentoCard {
        padV: 12
        padH: 14

        Item {
            width: parent.width
            height: 46

            // Dual emblem: kj-logo | divider | distro logo
            Row {
                id: heroEmblem
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "kj-logo"
                    size: 28
                    color: Theme.textPrimary
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.borderWidth
                    height: 20
                    color: Theme.borderSubtle
                }

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: SettingsService.distroIconName
                    size: 28
                    color: SettingsService.distroColor
                }
            }

            // OS + Compositor + Kernel
            Column {
                anchors.left: heroEmblem.right
                anchors.leftMargin: 14
                anchors.right: copySpecsBtn.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Row {
                    spacing: 6

                    UiText {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "title"
                        font.weight: Font.Bold
                        text: Strings.settingsShellName
                        color: Theme.textPrimary
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 18
                        implicitWidth: verLabel.implicitWidth + 10
                        radius: 5
                        color: Theme.surfaceSecondary
                        border.width: Theme.borderWidth
                        border.color: Theme.railModuleBorder

                        UiText {
                            id: verLabel
                            anchors.centerIn: parent
                            role: "micro"
                            tabular: true
                            font.weight: Font.DemiBold
                            text: Strings.settingsShellVersion
                            color: Theme.textSecondary
                        }
                    }

                    UiText {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "body"
                        text: "·"
                        color: Theme.textMuted
                    }

                    UiText {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "title"
                        font.weight: Font.Medium
                        text: SettingsService.distroPretty + " " + SettingsService.archName
                        color: Theme.textPrimary
                    }
                }

                UiText {
                    width: parent.width
                    role: "caption"
                    tabular: true
                    text: SettingsService.umbrielVersion
                        + " · Wayland · Kernel " + (SettingsService.kernelVersion || "—")
                    color: Theme.textMuted
                    elide: Text.ElideRight
                }
            }

            // Copy hardware specifications button
            Rectangle {
                id: copySpecsBtn
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 30
                implicitWidth: copyRow.implicitWidth + 18
                radius: Theme.radiusControl
                color: SettingsService.summaryCopied ? Theme.surfaceActive : Theme.surfaceSecondary
                border.width: Theme.borderWidth
                border.color: SettingsService.summaryCopied
                    ? Theme.surfaceActive
                    : (copyMouse.containsMouse ? Theme.borderHover : Theme.railModuleBorder)

                Behavior on border.color {
                    ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                }

                StateOverlay {
                    hovered: copyMouse.containsMouse
                    pressed: copyMouse.pressed
                    activeSurface: SettingsService.summaryCopied
                }

                transformOrigin: Item.Center
                scale: copyMouse.pressed ? Theme.pressScaleButton : 1.0
                Behavior on scale {
                    NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                }

                Row {
                    id: copyRow
                    anchors.centerIn: parent
                    spacing: 6

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: SettingsService.summaryCopied ? "check" : "copy"
                        size: 14
                        color: SettingsService.summaryCopied ? Theme.textOnActive : Theme.textSecondary
                    }

                    UiText {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "caption"
                        font.weight: Font.Medium
                        text: SettingsService.summaryCopied ? Strings.settingsCopied : Strings.settingsCopySpecs
                        color: SettingsService.summaryCopied ? Theme.textOnActive : Theme.textPrimary
                    }
                }

                MouseArea {
                    id: copyMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SettingsService.copySystemSummary()
                }
            }
        }
    }

    // ========================================================================
    // Direct 2x3 Hardware Bento Grid (zero outer wrapper / double nesting)
    // ========================================================================
    GridLayout {
        width: parent.width
        columns: 2
        columnSpacing: 10
        rowSpacing: 10

        Repeater {
            model: [
                {
                    id: "hw-cpu",
                    icon: "cpu",
                    label: Strings.settingsHwCpu,
                    value: SettingsService.cpuModel || "—",
                    detail: SettingsService.cpuDetail || ""
                },
                {
                    id: "hw-gpu",
                    icon: "layers",
                    label: Strings.settingsHwGpu,
                    value: SettingsService.gpuModel || "—",
                    detail: SettingsService.gpuDetail || ""
                },
                {
                    id: "hw-ram",
                    icon: "memory-stick",
                    label: Strings.settingsHwRam,
                    value: SettingsService.ramTotal || "—",
                    detail: SettingsService.ramDetail || ""
                },
                {
                    id: "hw-board",
                    icon: "circuit-board",
                    label: Strings.settingsHwBoard,
                    value: SettingsService.boardModel || "—",
                    detail: SettingsService.boardDetail || ""
                },
                {
                    id: "hw-storage",
                    icon: "hard-drive",
                    label: Strings.settingsHwStorage,
                    value: SettingsService.storageModel || "—",
                    detail: SettingsService.storageDetail || "",
                    usagePercent: SettingsService.storagePercent
                },
                {
                    id: "hw-display",
                    icon: "monitor",
                    label: Strings.settingsHwDisplay,
                    value: SettingsService.displaySummary || "—",
                    detail: SettingsService.displayDetail || "",
                    usagePercent: -1
                }
            ]

            delegate: Rectangle {
                required property var modelData
                objectName: modelData.id
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 96
                implicitHeight: Math.max(96, cardCol.implicitHeight + 24)
                radius: Theme.bentoCardRadius
                color: Theme.railModuleBg
                border.width: Theme.borderWidth
                border.color: Theme.railModuleBorder

                Behavior on color {
                    ColorAnimation { duration: Theme.animPopoverIn; easing.type: Easing.OutCubic }
                }

                Column {
                    id: cardCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    spacing: 5

                    Row {
                        spacing: 6

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: modelData.icon
                            size: 14
                            color: Theme.textMuted
                        }

                        UiText {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "micro"
                            font.weight: Font.DemiBold
                            text: modelData.label.toUpperCase()
                            color: Theme.textMuted
                        }
                    }

                    UiText {
                        width: parent.width
                        role: "body"
                        tabular: true
                        font.weight: Font.DemiBold
                        text: modelData.value
                        color: Theme.textPrimary
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    // Ceramic horizontal usage micro-bars (shown exclusively on Storage card for / and /home)
                    Column {
                        visible: modelData.id === "hw-storage" && SettingsService.storageVolumes.length > 0
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: modelData.id === "hw-storage" ? SettingsService.storageVolumes : []

                            delegate: Column {
                                required property var modelData
                                width: parent.width
                                spacing: 3

                                Rectangle {
                                    width: parent.width
                                    height: 4
                                    radius: 2
                                    color: Theme.surfaceTrack

                                    Rectangle {
                                        width: Math.max(4, Math.round(parent.width * Math.max(0, Math.min(100, modelData.percent || 0)) / 100.0))
                                        height: parent.height
                                        radius: 2
                                        color: (modelData.percent || 0) > 85 ? Theme.warning : Theme.accent
                                    }
                                }

                                UiText {
                                    width: parent.width
                                    role: "caption"
                                    tabular: true
                                    text: modelData.label || ""
                                    color: Theme.textSecondary
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }

                    UiText {
                        visible: modelData.id !== "hw-storage" && modelData.detail.length > 0
                        width: parent.width
                        role: "caption"
                        tabular: true
                        text: modelData.detail
                        color: Theme.textSecondary
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // ========================================================================
    // Compact Session & Environment Bento Card (on-demand read, 0% idle CPU)
    // ========================================================================
    BentoCard {
        padV: 11
        padH: 14

        Item {
            width: parent.width
            height: 40

            Column {
                anchors.left: parent.left
                anchors.right: sessionActionsRow.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Row {
                    spacing: 6

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "info"
                        size: 12
                        color: Theme.textMuted
                    }

                    UiText {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "micro"
                        font.weight: Font.DemiBold
                        text: Strings.settingsHwSession.toUpperCase()
                        color: Theme.textMuted
                    }
                }

                UiText {
                    width: parent.width
                    role: "caption"
                    tabular: true
                    text: (SettingsService.hostUser ? (SettingsService.hostUser + " · ") : "")
                        + SettingsService.quickshellVersion + " · PipeWire"
                    color: Theme.textPrimary
                    elide: Text.ElideRight
                }
            }

            Row {
                id: sessionActionsRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    height: 24
                    implicitWidth: cfgRow.implicitWidth + 14
                    radius: Theme.bentoRowRadius
                    color: SettingsService.configValid ? Theme.successSubtle : Theme.dangerSubtle
                    border.width: Theme.borderWidth
                    border.color: SettingsService.configValid ? Theme.successBorder : Theme.dangerBorder

                    Row {
                        id: cfgRow
                        anchors.centerIn: parent
                        spacing: 5

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: SettingsService.configValid ? "check" : "alert-circle"
                            size: 12
                            color: SettingsService.configValid ? Theme.success : Theme.danger
                        }

                        UiText {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "micro"
                            font.weight: Font.Medium
                            text: SettingsService.configValid ? Strings.settingsConfigValid : Strings.settingsConfigInvalid
                            color: SettingsService.configValid ? Theme.success : Theme.danger
                        }
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    height: 24
                    implicitWidth: refreshRow.implicitWidth + 14
                    radius: Theme.bentoRowRadius
                    color: Theme.surfaceSecondary
                    border.width: Theme.borderWidth
                    border.color: refreshMouse.containsMouse ? Theme.borderHover : Theme.railModuleBorder

                    Behavior on border.color {
                        ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                    }

                    StateOverlay {
                        hovered: refreshMouse.containsMouse
                        pressed: refreshMouse.pressed
                    }

                    transformOrigin: Item.Center
                    scale: refreshMouse.pressed ? Theme.pressScaleButton : 1.0
                    Behavior on scale {
                        NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                    }

                    Row {
                        id: refreshRow
                        anchors.centerIn: parent
                        spacing: 5

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "refresh-cw"
                            size: 12
                            color: Theme.textSecondary
                        }

                        UiText {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "micro"
                            font.weight: Font.Medium
                            text: Strings.settingsRefresh
                            color: Theme.textPrimary
                        }
                    }

                    MouseArea {
                        id: refreshMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SettingsService.refreshSystemInfo(true)
                    }
                }
            }
        }
    }
}
