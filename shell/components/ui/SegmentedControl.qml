import QtQuick
import "../../theme"

// Ceramic monochrome segmented control with single sliding active pill and anti-fly-in guard.
Rectangle {
    id: root

    // Array of { label, value, icon? } objects (or plain strings)
    property var model: []
    property var currentValue: ""
    property bool fillWidth: false
    property bool tabular: false
    property int controlHeight: 26
    property int horizontalPad: 10
    property string textRole: "micro"

    signal selected(var value)

    function _valOf(item) {
        if (item !== null && typeof item === "object") {
            return item.value !== undefined ? item.value : (item.val !== undefined ? item.val : item.label);
        }
        return item;
    }

    function _labelOf(item) {
        if (item !== null && typeof item === "object") {
            return String(item.label !== undefined ? item.label : _valOf(item));
        }
        return String(item);
    }

    function _iconOf(item) {
        if (item !== null && typeof item === "object" && item.icon) {
            return String(item.icon);
        }
        return "";
    }

    function _matches(a, b) {
        if (a === b) return true;
        if (typeof a === "number" && typeof b === "number") {
            return Math.abs(a - b) < 0.001;
        }
        return String(a) === String(b);
    }

    readonly property int activeIndex: {
        const list = root.model || [];
        for (let i = 0; i < list.length; ++i) {
            if (_matches(_valOf(list[i]), root.currentValue)) {
                return i;
            }
        }
        return -1;
    }

    readonly property Item activeItem: (activeIndex >= 0 && activeIndex < segRepeater.count)
        ? segRepeater.itemAt(activeIndex)
        : null

    height: controlHeight
    implicitWidth: fillWidth ? 180 : (segRow.implicitWidth + 4)
    radius: Theme.radiusControl
    color: Theme.surfaceTrack
    border.width: 0

    Item {
        id: innerTrack
        anchors.fill: parent
        anchors.margins: 2

        // Single sliding ceramic pill indicator
        Rectangle {
            id: activePill
            property bool ready: false

            visible: Boolean(root.activeItem && root.activeItem.width > 0)
            y: 0
            height: parent.height
            radius: 6
            color: Theme.surfaceActive
            border.width: Theme.borderWidth
            border.color: Theme.borderActive
            x: root.activeItem ? root.activeItem.x : 0
            width: root.activeItem ? root.activeItem.width : 0

            Behavior on x {
                enabled: activePill.ready && Theme.motionEnabled
                NumberAnimation {
                    duration: Theme.animPillSlide
                    easing.type: Theme.motionLevel === "spring" ? Easing.OutBack : Easing.OutCubic
                    easing.overshoot: 0.45
                }
            }

            Behavior on width {
                enabled: activePill.ready && Theme.motionEnabled
                NumberAnimation {
                    duration: Theme.animPillSlide
                    easing.type: Theme.motionLevel === "spring" ? Easing.OutBack : Easing.OutCubic
                    easing.overshoot: 0.45
                }
            }

            Component.onCompleted: {
                Qt.callLater(function() {
                    activePill.ready = true;
                });
            }
        }

        Row {
            id: segRow
            anchors.fill: root.fillWidth ? parent : undefined
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            readonly property int itemCount: Math.max(1, (root.model || []).length)
            readonly property real equalItemWidth: (innerTrack.width - (2 * (itemCount - 1))) / itemCount

            Repeater {
                id: segRepeater
                model: root.model

                delegate: Rectangle {
                    required property var modelData
                    required property int index

                    readonly property var optVal: root._valOf(modelData)
                    readonly property string optLabel: root._labelOf(modelData)
                    readonly property string optIcon: root._iconOf(modelData)
                    readonly property bool active: index === root.activeIndex

                    height: innerTrack.height
                    width: root.fillWidth ? segRow.equalItemWidth : (optContent.implicitWidth + (root.horizontalPad * 2))
                    radius: 5
                    color: "transparent"

                    StateOverlay {
                        hovered: optMouse.containsMouse
                        pressed: optMouse.pressed
                        activeSurface: active
                    }

                    Row {
                        id: optContent
                        anchors.centerIn: parent
                        spacing: 5

                        Icon {
                            visible: optIcon.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            name: optIcon
                            size: 14
                            color: active ? Theme.textOnActive : Theme.textSecondary

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.motionEnabled ? Math.round(120 * Theme.motionScale) : 0
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        UiText {
                            anchors.verticalCenter: parent.verticalCenter
                            role: root.textRole
                            tabular: root.tabular
                            font.weight: active ? Font.DemiBold : Font.Medium
                            text: optLabel
                            color: active ? Theme.textOnActive : Theme.textSecondary

                            Behavior on color {
                                ColorAnimation {
                                    duration: Theme.motionEnabled ? Math.round(120 * Theme.motionScale) : 0
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: optMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!active) {
                                root.selected(optVal);
                            }
                        }
                    }
                }
            }
        }
    }
}
