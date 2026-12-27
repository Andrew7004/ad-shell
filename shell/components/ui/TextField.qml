import QtQuick
import "../../theme"

Rectangle {
    id: root

    property alias text: input.text
    property string placeholder: ""
    property bool password: false
    property bool error: false
    property bool enabled: true
    property int fieldHeight: 40
    property int fontSize: Theme.fontSizeMd
    property alias inputItem: input

    signal accepted()
    signal escaped()

    height: fieldHeight
    radius: Theme.radiusControl
    color: error ? Theme.dangerSubtle : Theme.surfaceSecondary
    border.width: input.activeFocus ? 1.5 : Theme.borderWidth
    border.color: error
        ? Theme.dangerBorder
        : (input.activeFocus ? Theme.accent : Theme.borderSubtle)
    opacity: enabled ? 1.0 : 0.55

    Behavior on color {
        ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
    }

    Behavior on border.color {
        ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
    }

    function focusInput() {
        input.forceActiveFocus();
    }

    UiText {
        anchors.left: parent.left
        anchors.leftMargin: Theme.space3
        anchors.right: parent.right
        anchors.rightMargin: Theme.space3
        anchors.verticalCenter: parent.verticalCenter
        role: "body"
        text: root.placeholder
        color: Theme.textMuted
        visible: input.text.length === 0
        elide: Text.ElideRight
    }

    TextInput {
        id: input
        anchors.left: parent.left
        anchors.leftMargin: Theme.space3
        anchors.right: parent.right
        anchors.rightMargin: Theme.space3
        anchors.verticalCenter: parent.verticalCenter
        renderType: Theme.fontRenderType
        color: Theme.textPrimary
        selectionColor: Theme.surfaceHover
        selectedTextColor: Theme.textPrimary
        font.family: Theme.fontFamily
        font.pixelSize: root.fontSize
        echoMode: root.password ? TextInput.Password : TextInput.Normal
        enabled: root.enabled
        clip: true

        Keys.onReturnPressed: root.accepted()
        Keys.onEnterPressed: root.accepted()
        Keys.onEscapePressed: root.escaped()
    }
}
