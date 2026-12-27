import QtQuick
import "../../theme"

// Unified Ceramic Coral pill switch (fully rounded track + circular white thumb).
Rectangle {
    id: root

    property bool checked: false
    property bool enabled: true
    property bool interactive: true
    property bool compact: false

    readonly property bool isInteractive: enabled && interactive

    signal toggled(bool nextChecked)

    width: compact ? 30 : 34
    height: compact ? 18 : 20
    radius: height / 2
    color: checked ? Theme.accent : Theme.switchTrackOff
    border.width: 0
    opacity: isInteractive ? 1.0 : 0.48
    transformOrigin: Item.Center
    scale: (Theme.motionEnabled && isInteractive && switchMouse.pressed) ? 0.94 : 1.0

    Behavior on scale {
        NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
    }

    Behavior on color {
        ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
    }

    Rectangle {
        width: root.compact ? 12 : 14
        height: root.compact ? 12 : 14
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? (parent.width - width - 3) : 3
        color: Theme.textOnAccent

        Behavior on x {
            NumberAnimation {
                duration: Theme.animPillSlide
                easing.type: Easing.OutCubic
            }
        }
    }

    MouseArea {
        id: switchMouse
        anchors.fill: parent
        enabled: root.isInteractive
        cursorShape: root.isInteractive ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.toggled(!root.checked)
    }
}
