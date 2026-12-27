import QtQuick
import "../../theme"

Rectangle {
    id: root

    property string text: ""
    property string iconName: ""
    property int iconSize: 14
    property string variant: "secondary" // "primary" | "secondary" | "ghost" | "dangerConfirm"
    property string size: "default"      // "small" | "compact" | "default" | "large"
    property bool enabled: true
    property bool iconOnly: text.length === 0

    signal clicked()

    readonly property bool isCompact: size === "compact" || size === "small"
    readonly property int targetHeight: isCompact ? 26 : (size === "large" ? 40 : 32)
    readonly property int horizontalPad: iconOnly ? 0 : (isCompact ? (Theme.space2 + 2) : (size === "large" ? Theme.space4 : Theme.space3))

    height: targetHeight
    implicitWidth: iconOnly
        ? targetHeight
        : (contentRow.implicitWidth + horizontalPad * 2)
    radius: isCompact ? Theme.bentoRowRadius : Theme.radiusControl

    color: {
        if (!enabled) {
            return variant === "primary" ? Theme.gray600 : Theme.surfaceSecondary;
        }
        if (variant === "primary") {
            return mouseArea.containsMouse ? Theme.accentHover : Theme.accent;
        }
        if (variant === "dangerConfirm") {
            return Theme.dangerSubtle;
        }
        if (variant === "ghost") {
            return "transparent";
        }
        return Theme.surfaceSecondary;
    }

    border.width: (variant === "ghost" || variant === "primary") ? 0 : Theme.borderWidth
    border.color: {
        if (variant === "primary") {
            return "transparent";
        }
        if (variant === "dangerConfirm") {
            return (enabled && mouseArea.containsMouse) ? Theme.danger : Theme.dangerBorder;
        }
        return (enabled && mouseArea.containsMouse) ? Theme.borderHover : Theme.borderSubtle;
    }

    opacity: enabled ? 1.0 : 0.5
    transformOrigin: Item.Center
    scale: (enabled && mouseArea.pressed) ? Theme.pressScaleButton : 1.0

    Behavior on color {
        enabled: root.variant !== "ghost"
        ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
    }

    Behavior on scale {
        NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
    }

    Behavior on border.color {
        ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
    }

    StateOverlay {
        hovered: root.enabled && mouseArea.containsMouse
        pressed: root.enabled && mouseArea.pressed
        activeSurface: root.variant === "primary"
        tintColor: root.variant === "dangerConfirm"
            ? Theme.danger
            : (root.variant === "primary" ? Theme.textOnAccent : Theme.stateTint)
    }

    readonly property color fgColor: {
        if (variant === "primary") {
            return Theme.textOnAccent;
        }
        if (variant === "dangerConfirm") {
            return Theme.danger;
        }
        if (variant === "ghost") {
            return mouseArea.containsMouse ? Theme.textPrimary : Theme.textMuted;
        }
        return Theme.textPrimary;
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        Icon {
            visible: root.iconName.length > 0
            anchors.verticalCenter: parent.verticalCenter
            name: root.iconName
            size: root.iconSize
            color: (root.variant === "secondary" && !mouseArea.containsMouse) ? Theme.textSecondary : root.fgColor
        }

        UiText {
            visible: root.text.length > 0
            anchors.verticalCenter: parent.verticalCenter
            role: root.isCompact ? "caption" : (root.size === "large" ? "title" : "body")
            text: root.text
            color: root.fgColor
            font.weight: (root.variant === "dangerConfirm" || root.variant === "primary") ? Font.DemiBold : Font.Medium
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
