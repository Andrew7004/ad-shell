import QtQuick
import "../../theme"
import "../../services"

// Animate-UI-style monochrome ceramic sun/moon toggle button (180Hz zero-freeze).
Rectangle {
    id: root

    property string label: ""
    property bool islandStyle: false
    property bool compactInline: false

    readonly property bool isDark: Theme.isDark
    readonly property int iconAnimDur: Theme.motionLevel === "off"
        ? 0
        : (Theme.motionLevel === "reduced" ? 130 : 220)
    readonly property int iconAnimEasing: Theme.motionLevel === "spring" ? Easing.OutBack : Easing.OutCubic

    height: compactInline ? Theme.barControlHeight : (islandStyle ? Theme.barModuleHeight : 30)
    implicitWidth: compactInline
        ? Theme.barControlHeight
        : (label.length > 0 ? (btnRow.implicitWidth + 18) : (islandStyle ? 30 : 34))
    radius: compactInline ? Theme.radiusRailControl : (islandStyle ? Theme.radiusRailModule : Theme.radiusControl)
    color: compactInline ? "transparent" : (islandStyle ? Theme.railModuleBg : Theme.surfaceSecondary)
    border.width: compactInline ? 0 : Theme.borderWidth
    border.color: compactInline ? "transparent" : (btnMouse.containsMouse ? Theme.borderHover : Theme.railModuleBorder)

    Behavior on color {
        enabled: !root.compactInline
        ColorAnimation { duration: Theme.animPopoverIn; easing.type: Easing.OutCubic }
    }

    Behavior on border.color {
        enabled: !root.compactInline
        ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
    }

    StateOverlay {
        hovered: btnMouse.containsMouse
        pressed: btnMouse.pressed
    }

    transformOrigin: Item.Center
    scale: btnMouse.pressed ? Theme.pressScaleButton : 1.0

    Behavior on scale {
        NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
    }

    Row {
        id: btnRow
        anchors.centerIn: parent
        spacing: 6

        Item {
            width: 16
            height: 16
            anchors.verticalCenter: parent.verticalCenter

            Icon {
                anchors.centerIn: parent
                name: "sun"
                size: 16
                color: Theme.textPrimary
                rotation: root.isDark ? 90 : 0
                scale: root.isDark ? 0.45 : 1.0
                opacity: root.isDark ? 0.0 : 1.0

                Behavior on rotation {
                    NumberAnimation {
                        duration: root.iconAnimDur
                        easing.type: root.iconAnimEasing
                        easing.overshoot: 0.55
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: root.iconAnimDur
                        easing.type: root.iconAnimEasing
                        easing.overshoot: 0.55
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: root.iconAnimDur
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Icon {
                anchors.centerIn: parent
                name: "moon"
                size: 16
                color: Theme.textPrimary
                rotation: root.isDark ? 0 : -90
                scale: root.isDark ? 1.0 : 0.45
                opacity: root.isDark ? 1.0 : 0.0

                Behavior on rotation {
                    NumberAnimation {
                        duration: root.iconAnimDur
                        easing.type: root.iconAnimEasing
                        easing.overshoot: 0.55
                    }
                }
                Behavior on scale {
                    NumberAnimation {
                        duration: root.iconAnimDur
                        easing.type: root.iconAnimEasing
                        easing.overshoot: 0.55
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: root.iconAnimDur
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

        UiText {
            visible: root.label.length > 0
            anchors.verticalCenter: parent.verticalCenter
            role: "caption"
            font.weight: Font.DemiBold
            text: root.label
            color: Theme.textPrimary
        }
    }

    MouseArea {
        id: btnMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: SettingsService.setThemeMode(Theme.isDark ? "light" : "dark")
    }
}
