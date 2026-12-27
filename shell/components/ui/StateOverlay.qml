import QtQuick
import "../../theme"

// GPU-cheap hover/press tint overlay: animates opacity only on a fixed RGB color,
// eliminating dark-mode RGB-to-black flash artifacts when transitioning to transparent.
Rectangle {
    id: root

    property bool hovered: false
    property bool pressed: false
    property bool activeSurface: false
    property color tintColor: activeSurface ? Theme.textOnActive : Theme.stateTint
    property real hoverOpacity: activeSurface ? Theme.stateActiveHoverOpacity : Theme.stateHoverOpacity
    property real pressOpacity: activeSurface ? Theme.stateActivePressOpacity : Theme.statePressOpacity

    anchors.fill: parent
    radius: parent && parent.radius !== undefined ? parent.radius : 0
    color: tintColor
    opacity: pressed ? pressOpacity : (hovered ? hoverOpacity : 0.0)

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.motionEnabled
                ? Math.round((root.hovered || root.pressed ? 95 : 130) * Theme.motionScale)
                : 0
            easing.type: Easing.OutCubic
        }
    }
}
