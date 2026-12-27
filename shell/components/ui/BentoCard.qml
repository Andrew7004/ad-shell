import QtQuick
import "../../theme"

Rectangle {
    id: root

    property int pad: Theme.bentoCardPadding
    property int padV: pad
    property int padH: pad
    property bool bordered: false
    property bool hoverTracking: false
    property bool showTopHighlight: false
    readonly property alias hovered: cardHover.hovered
    property alias spacing: innerColumn.spacing
    default property alias content: innerColumn.data

    width: parent ? parent.width : 0
    implicitHeight: innerColumn.implicitHeight + (padV * 2)
    height: implicitHeight
    radius: Theme.bentoCardRadius
    color: Theme.railModuleBg
    border.width: bordered ? Theme.borderWidth : 0
    border.color: Theme.railModuleBorder

    Behavior on color {
        ColorAnimation { duration: Theme.animPopoverIn; easing.type: Easing.OutCubic }
    }

    // Subtle 1px top ceramic highlight (zero GPU shadow cost)
    Rectangle {
        visible: root.showTopHighlight
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: root.radius
        anchors.rightMargin: root.radius
        anchors.topMargin: 1
        height: 1
        color: Theme.cardTopHighlight
    }

    HoverHandler {
        id: cardHover
        enabled: root.hoverTracking
    }

    Column {
        id: innerColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: root.padH
        anchors.rightMargin: root.padH
        anchors.topMargin: root.padV
        spacing: Theme.space1
    }
}
