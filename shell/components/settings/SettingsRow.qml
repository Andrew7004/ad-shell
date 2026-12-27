import QtQuick
import "../../theme"
import "../ui"

// Reusable Bento row with left title/subtitle and right-aligned control slot
Item {
    id: root

    property string title: ""
    property string description: ""
    property bool showDivider: false
    default property alias controlData: controlSlot.data

    width: parent ? parent.width : 0
    implicitHeight: (showDivider ? 9 : 0) + Math.max(30, Math.max(textCol.implicitHeight, controlSlot.implicitHeight))
    height: implicitHeight

    Rectangle {
        visible: root.showDivider
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Theme.borderWidth
        color: Theme.railModuleBorder
    }

    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: root.showDivider ? 9 : 0
        anchors.bottom: parent.bottom

        Column {
            id: textCol
            anchors.left: parent.left
            anchors.right: controlSlot.left
            anchors.rightMargin: Theme.space3
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            UiText {
                width: parent.width
                role: "body"
                text: root.title
                color: Theme.textPrimary
                elide: Text.ElideRight
            }

            UiText {
                visible: root.description.length > 0
                width: parent.width
                role: "micro"
                text: root.description
                color: Theme.textMuted
                elide: Text.ElideRight
            }
        }

        Row {
            id: controlSlot
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.bentoSpacing
        }
    }
}
