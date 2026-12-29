import QtQuick
import "../../theme"

// Reusable Ceramic Bento Window Chrome:
// Rounded outer bezel + full-width elevated title pill (left icon/title + optional inline controls + | — □ ×).
Rectangle {
    id: root

    property var targetWindow: null
    property string title: ""
    property string iconName: ""
    property bool showMinimize: true
    property bool showMaximize: true
    property bool frameless: false
    property int bezelPadding: 5
    property int chromeSpacing: 5
    property int titleBarHeight: 32
    // Title pill and its buttons (toned windows such as Files pass Theme.tone* colors)
    property color pillColor: Theme.windowTitlePillBg
    property color buttonColor: Theme.surfaceSecondary

    default property alias contentData: bodySlot.data
    property alias headerExtra: extraSlot.data

    signal minimizeRequested()
    signal maximizeRequested()
    signal closeRequested()

    // Minimize: the window first collapses up into its top edge, toward the bar, and fades;
    // only then is minimizeRequested emitted. Umbriel 1.1.0 can only shrink a minimizing
    // window toward the bottom of the screen, and an already invisible window shows none of
    // that. The window's look comes back once the compositor has hidden it.
    property real _lift: 0
    readonly property Item _liftTarget: (targetWindow && targetWindow.contentItem) ? targetWindow.contentItem : null

    function requestMinimize() {
        if (!Theme.motionEnabled || !_liftTarget || liftAnim.running) {
            minimizeRequested();
            return;
        }
        liftReset.stop();
        _liftTarget.transform = [liftScale];
        liftAnim.restart();
    }

    on_LiftChanged: {
        if (_liftTarget) {
            _liftTarget.opacity = 1.0 - _lift;
        }
    }

    Scale {
        id: liftScale
        origin.x: root._liftTarget ? root._liftTarget.width / 2 : 0
        origin.y: 0
        xScale: 1.0 - 0.6 * root._lift
        yScale: 1.0 - 0.9 * root._lift
    }

    NumberAnimation {
        id: liftAnim
        target: root
        property: "_lift"
        from: 0.0
        to: 1.0
        duration: Math.round(230 * Theme.motionScale)
        easing.type: Easing.InCubic
        onFinished: {
            root.minimizeRequested();
            liftReset.restart();
        }
    }

    Timer {
        id: liftReset
        interval: 700
        onTriggered: {
            root._lift = 0;
            if (root._liftTarget) {
                root._liftTarget.transform = [];
            }
        }
    }

    radius: frameless ? 0 : 14
    color: Theme.windowBezelBg
    antialiasing: true

    Behavior on color {
        ColorAnimation { duration: Theme.animTheme; easing.type: Easing.OutCubic }
    }

    CrispBorder {
        visible: !root.frameless
        radius: root.radius
        borderWidth: Theme.borderWidth
        borderColor: Theme.windowBezelBorder
        z: 100
    }

    // Full-width elevated ceramic title pill
    Rectangle {
        id: titlePill
        visible: !root.frameless
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: root.bezelPadding
        anchors.rightMargin: root.bezelPadding
        anchors.topMargin: root.bezelPadding
        height: root.titleBarHeight
        radius: 10
        color: root.pillColor
        border.width: Theme.borderWidth
        border.color: Theme.borderHairline

        Behavior on color {
            ColorAnimation { duration: Theme.animTheme; easing.type: Easing.OutCubic }
        }

        // Native window drag & double-click maximize on empty titlebar area (Qt6 Pointer Handlers coexist cleanly)
        DragHandler {
            target: null
            onActiveChanged: {
                if (active && root.targetWindow && root.targetWindow.startSystemMove) {
                    root.targetWindow.startSystemMove();
                }
            }
        }

        TapHandler {
            enabled: root.showMaximize
            acceptedButtons: Qt.LeftButton
            onDoubleTapped: root.maximizeRequested()
        }

        // Left: optional icon + window title
        Row {
            id: leftTitleRow
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Rectangle {
                visible: root.iconName.length > 0
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                radius: Theme.bentoRowRadius
                color: root.buttonColor

                Icon {
                    anchors.centerIn: parent
                    name: root.iconName
                    size: 14
                    color: Theme.textPrimary
                }
            }

            UiText {
                anchors.verticalCenter: parent.verticalCenter
                role: "title"
                font.weight: Font.DemiBold
                text: root.title
                color: Theme.textPrimary
                elide: Text.ElideRight
            }
        }

        // Optional inline controls slot (e.g. FilesWindow breadcrumbs/toolbar)
        Item {
            id: extraSlot
            anchors.left: leftTitleRow.right
            anchors.leftMargin: 10
            anchors.right: rightControlsRow.left
            anchors.rightMargin: 8
            anchors.top: parent.top
            anchors.bottom: parent.bottom
        }

        // Right: vertical hairline divider + minimalist — □ × window controls
        Row {
            id: rightControlsRow
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Rectangle {
                visible: extraSlot.children.length > 0
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 14
                color: Theme.borderHairline
            }

            Item {
                visible: extraSlot.children.length > 0
                width: 2
                height: 1
            }

            // Minimize (—)
            Rectangle {
                visible: root.showMinimize
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                radius: Theme.bentoRowRadius
                color: root.buttonColor

                StateOverlay {
                    hovered: minBtnMouse.containsMouse
                    pressed: minBtnMouse.pressed
                }

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: 3
                    name: "minus"
                    size: 12
                    color: minBtnMouse.containsMouse ? Theme.textPrimary : Theme.windowControlFg
                }

                MouseArea {
                    id: minBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.requestMinimize()
                }
            }

            // Maximize / Restore (□)
            Rectangle {
                visible: root.showMaximize
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                radius: Theme.bentoRowRadius
                color: root.buttonColor

                StateOverlay {
                    hovered: maxBtnMouse.containsMouse
                    pressed: maxBtnMouse.pressed
                }

                Icon {
                    anchors.centerIn: parent
                    name: "square"
                    size: 11
                    color: maxBtnMouse.containsMouse ? Theme.textPrimary : Theme.windowControlFg
                }

                MouseArea {
                    id: maxBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.maximizeRequested()
                }
            }

            // Close (×)
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                radius: Theme.bentoRowRadius
                color: root.buttonColor

                StateOverlay {
                    hovered: clsBtnMouse.containsMouse
                    pressed: clsBtnMouse.pressed
                    tintColor: Theme.danger
                }

                Icon {
                    anchors.centerIn: parent
                    name: "x"
                    size: 13
                    color: clsBtnMouse.containsMouse ? Theme.danger : Theme.windowControlFg
                }

                MouseArea {
                    id: clsBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.closeRequested()
                }
            }
        }
    }

    // Main window content area below the title pill
    Item {
        id: bodySlot
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: root.frameless ? parent.top : titlePill.bottom
        anchors.bottom: parent.bottom
        anchors.leftMargin: root.frameless ? 0 : root.bezelPadding
        anchors.rightMargin: root.frameless ? 0 : root.bezelPadding
        anchors.topMargin: root.frameless ? 0 : root.chromeSpacing
        anchors.bottomMargin: root.frameless ? 0 : root.bezelPadding
    }
}
