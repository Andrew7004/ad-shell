import QtQuick
import "../../theme"

Rectangle {
    id: root

    property bool bento: false
    property color accentColor: "transparent"
    property int accentWidth: 3

    radius: Theme.radiusPanel
    color: bento ? Theme.railBg : Theme.surfaceFrosted
    antialiasing: true

    Behavior on color {
        ColorAnimation { duration: Theme.animPopoverIn; easing.type: Easing.OutCubic }
    }

    CrispBorder {
        radius: root.radius
        borderWidth: Theme.borderWidth
        borderColor: Theme.borderFrosted
        z: 100
    }

    Rectangle {
        visible: root.accentColor !== Qt.rgba(0, 0, 0, 0)
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: root.accentWidth
        color: root.accentColor
        z: 10
    }
}
