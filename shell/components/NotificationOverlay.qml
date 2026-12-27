import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../i18n"
import "../services"
import "ui"

// Centered toast overlay below TopBar with ceramic water-drop absorption into TopBar's bell.
// Lazy-loaded strictly while toasts exist (0 RAM/CPU at rest).
Loader {
    id: notificationLoader
    active: NotificationService.toasts.length > 0
    sourceComponent: notificationWindowComponent

    Component {
        id: notificationWindowComponent

        PanelWindow {
            id: overlayWindow

            readonly property real screenW: (screen && screen.width > 0) ? screen.width : 2560
            readonly property real overlayLeft: (screenW - width) / 2.0
            readonly property real localBellX: NotificationService.bellAnchorX - overlayLeft
            readonly property real localBellY: NotificationService.bellAnchorY

            anchors {
                top: true
            }
            margins {
                top: 0
            }

            // Bounded swapchain covering the island + centered toast column (no 2560x1440 buffer)
            implicitWidth: Math.max(760, Math.round(NotificationService.barWidth + 120))
            implicitHeight: 400
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            // Click-through everywhere except over active toast cards (TopBar stays 100% interactive)
            mask: Region {
                item: toastColumn
            }

            WlrLayershell.namespace: "kj-notifications"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Column {
                id: toastColumn
                anchors.horizontalCenter: parent.horizontalCenter
                y: Theme.popoverTopOffset + 2
                width: 288
                spacing: Theme.space2

                move: Transition {
                    NumberAnimation {
                        properties: "y"
                        duration: Theme.motionEnabled ? Math.round(160 * Theme.motionScale) : 0
                        easing.type: Easing.OutCubic
                    }
                }

                Repeater {
                    model: NotificationService.toasts

                    delegate: Item {
                        id: toastSlot
                        required property var modelData

                        readonly property bool isCritical: Boolean(modelData && modelData.critical)
                        readonly property bool isWarning: Boolean(
                            modelData && !modelData.critical &&
                            ((modelData.summary || "").toLowerCase().indexOf("sin conexión") !== -1 ||
                             (modelData.summary || "").toLowerCase().indexOf("advertencia") !== -1)
                        )
                        readonly property bool isCapture: Boolean(
                            modelData && (modelData.appName || "") === Strings.captureAppName
                        )

                        readonly property real fullW: toastColumn.width
                        readonly property real fullH: Math.max(54, toastBento.implicitHeight + (Theme.bentoPadding * 2))

                        width: fullW
                        height: fullH

                        property bool exiting: false
                        property bool absorbing: false
                        property string pendingEndAction: ""

                        // Animated shell properties for entrance, dismissal, and water-drop absorption
                        property real shellW: fullW
                        property real shellH: fullH
                        property real shellRadius: Theme.radiusPanel
                        property real offsetX: 0
                        property real offsetY: Theme.motionEnabled ? -12 : 0
                        property real dropRot: 0
                        property real targetDx: 0
                        property real targetDy: -40

                        function triggerExit(action) {
                            if (exiting || absorbing) {
                                return;
                            }
                            exiting = true;
                            pendingEndAction = action;
                            enterAnim.stop();
                            exitAnim.restart();
                        }

                        function startAbsorption() {
                            if (exiting || absorbing) {
                                return;
                            }
                            absorbing = true;
                            enterAnim.stop();
                            // Compute vector from this toast's center to TopBar's bell center
                            const centerInWin = toastSlot.mapToItem(overlayWindow.contentItem, toastSlot.width / 2, toastSlot.height / 2);
                            targetDx = overlayWindow.localBellX - centerInWin.x;
                            targetDy = overlayWindow.localBellY - centerInWin.y;
                            dropRot = targetDx >= 0 ? 18 : -18;
                            absorbAnim.restart();
                        }

                        Component.onCompleted: enterAnim.restart()

                        Connections {
                            target: NotificationService
                            function onToastExpiring(entryId) {
                                if (toastSlot.modelData && toastSlot.modelData.id === entryId) {
                                    toastSlot.startAbsorption();
                                }
                            }
                        }

                        // Soft downward reveal centered beneath the island (180ms OutCubic)
                        ParallelAnimation {
                            id: enterAnim
                            NumberAnimation {
                                target: toastSlot; property: "offsetY"
                                from: Theme.motionEnabled ? -12 : 0; to: 0
                                duration: Theme.motionEnabled ? Math.round(180 * Theme.motionScale) : 0
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                target: toastCard; property: "opacity"
                                from: Theme.motionEnabled ? 0.0 : 1.0; to: 1.0
                                duration: Theme.motionEnabled ? Math.round(180 * Theme.motionScale) : 0
                                easing.type: Easing.OutCubic
                            }
                        }

                        // Clean manual dismissal (no absorption)
                        ParallelAnimation {
                            id: exitAnim
                            onFinished: {
                                if (!toastSlot.modelData) {
                                    return;
                                }
                                if (toastSlot.pendingEndAction === "activate") {
                                    NotificationService.activate(toastSlot.modelData);
                                } else {
                                    NotificationService.dismiss(toastSlot.modelData.id);
                                }
                            }
                            NumberAnimation {
                                target: toastSlot; property: "offsetY"
                                to: -10
                                duration: Theme.motionEnabled ? Math.round(120 * Theme.motionScale) : 0
                                easing.type: Easing.InCubic
                            }
                            NumberAnimation {
                                target: toastCard; property: "opacity"
                                to: 0.0
                                duration: Theme.motionEnabled ? Math.round(120 * Theme.motionScale) : 0
                                easing.type: Easing.InCubic
                            }
                        }

                        // Water-drop absorption choreography: Phase 1 Condensation (105ms) -> Phase 2 Arc Flight (220ms)
                        SequentialAnimation {
                            id: absorbAnim
                            onFinished: {
                                if (toastSlot.modelData) {
                                    NotificationService.completeAbsorption(toastSlot.modelData.id);
                                }
                            }

                            // Phase 1: Text fades fast (75ms) while card condenses into a 14x18 ceramic water-drop (105ms)
                            ParallelAnimation {
                                NumberAnimation {
                                    target: toastBento; property: "opacity"
                                    to: 0.0; duration: Math.round(75 * Theme.motionScale)
                                    easing.type: Easing.InCubic
                                }
                                NumberAnimation {
                                    target: toastSlot; property: "shellW"
                                    to: 14; duration: Math.round(105 * Theme.motionScale)
                                    easing.type: Easing.InCubic
                                }
                                NumberAnimation {
                                    target: toastSlot; property: "shellH"
                                    to: 18; duration: Math.round(105 * Theme.motionScale)
                                    easing.type: Easing.InCubic
                                }
                                NumberAnimation {
                                    target: toastSlot; property: "shellRadius"
                                    to: 9; duration: Math.round(105 * Theme.motionScale)
                                    easing.type: Easing.InCubic
                                }
                                NumberAnimation {
                                    target: toastSlot; property: "offsetY"
                                    to: -6; duration: Math.round(105 * Theme.motionScale)
                                    easing.type: Easing.InCubic
                                }
                            }

                            // Phase 2: Curved arc flight into bell center (OutCubic X + InQuad Y -> organic arc)
                            ParallelAnimation {
                                NumberAnimation {
                                    target: toastSlot; property: "offsetX"
                                    to: toastSlot.targetDx
                                    duration: Math.round(220 * Theme.motionScale)
                                    easing.type: Easing.OutCubic
                                }
                                NumberAnimation {
                                    target: toastSlot; property: "offsetY"
                                    to: toastSlot.targetDy
                                    duration: Math.round(220 * Theme.motionScale)
                                    easing.type: Easing.InQuad
                                }
                                NumberAnimation {
                                    target: toastCard; property: "rotation"
                                    to: toastSlot.dropRot
                                    duration: Math.round(180 * Theme.motionScale)
                                    easing.type: Easing.OutCubic
                                }
                                NumberAnimation {
                                    target: toastSlot; property: "shellW"
                                    to: 8; duration: Math.round(220 * Theme.motionScale)
                                    easing.type: Easing.InCubic
                                }
                                NumberAnimation {
                                    target: toastSlot; property: "shellH"
                                    to: 10; duration: Math.round(220 * Theme.motionScale)
                                    easing.type: Easing.InCubic
                                }
                                NumberAnimation {
                                    target: toastCard; property: "opacity"
                                    to: 0.2; duration: Math.round(220 * Theme.motionScale)
                                    easing.type: Easing.InQuad
                                }
                            }
                        }

                        // 1-layer ceramic toast (radius 13, elevated surface + crisp 1px border)
                        Rectangle {
                            id: toastCard
                            anchors.centerIn: parent
                            width: toastSlot.shellW
                            height: toastSlot.shellH
                            radius: toastSlot.absorbing ? toastSlot.shellRadius : 13
                            color: toastSlot.absorbing ? Theme.accent : Theme.surfaceCard
                            border.width: Theme.borderWidth
                            border.color: toastSlot.absorbing ? Theme.accent : Theme.borderFrosted
                            clip: true
                            opacity: Theme.motionEnabled ? 0.0 : 1.0
                            transformOrigin: Item.Center
                            transform: Translate {
                                x: toastSlot.offsetX
                                y: toastSlot.offsetY
                            }

                            Behavior on color {
                                ColorAnimation { duration: Math.round(90 * Theme.motionScale); easing.type: Easing.OutCubic }
                            }

                            Item {
                                id: toastBento
                                width: toastSlot.fullW - 20
                                implicitHeight: Math.max(24, textCol.implicitHeight) + 20
                                height: implicitHeight
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.top
                                anchors.topMargin: 10

                                Item {
                                    width: parent.width
                                    height: Math.max(24, textCol.implicitHeight)

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: toastSlot.triggerExit("activate")
                                    }

                                    // 24x24 semantic Lucide badge
                                    Rectangle {
                                        id: iconBadge
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        width: 24
                                        height: 24
                                        radius: Theme.bentoRowRadius
                                        color: toastSlot.isCritical
                                            ? Theme.dangerSubtle
                                            : (toastSlot.isWarning ? Theme.warningSubtle : Theme.surfaceActive)
                                        border.width: (toastSlot.isCritical || toastSlot.isWarning) ? Theme.borderWidth : 0
                                        border.color: toastSlot.isCritical
                                            ? Theme.dangerBorder
                                            : (toastSlot.isWarning ? Theme.warningBorder : "transparent")

                                        Icon {
                                            anchors.centerIn: parent
                                            name: toastSlot.isCritical
                                                ? "alert-circle"
                                                : (toastSlot.isWarning ? "alert-triangle" : (toastSlot.isCapture ? "crop" : "bell"))
                                            size: 14
                                            color: toastSlot.isCritical
                                                ? Theme.danger
                                                : (toastSlot.isWarning ? Theme.warning : Theme.textOnActive)
                                        }
                                    }

                                    Column {
                                        id: textCol
                                        anchors.left: iconBadge.right
                                        anchors.leftMargin: Theme.space2
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        spacing: 2

                                        Item {
                                            width: parent.width
                                            height: 16

                                            UiText {
                                                anchors.left: parent.left
                                                anchors.right: closeBtn.left
                                                anchors.rightMargin: Theme.space1
                                                anchors.verticalCenter: parent.verticalCenter
                                                role: "micro"
                                                text: (toastSlot.modelData && toastSlot.modelData.appName)
                                                    ? toastSlot.modelData.appName
                                                    : Strings.notificationFallbackApp
                                                color: toastSlot.isCritical
                                                    ? Theme.danger
                                                    : (toastSlot.isWarning ? Theme.warning : Theme.textMuted)
                                                elide: Text.ElideRight
                                            }

                                            Rectangle {
                                                id: closeBtn
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 18
                                                height: 18
                                                radius: 5
                                                color: "transparent"

                                                StateOverlay {
                                                    hovered: closeMouse.containsMouse
                                                    pressed: closeMouse.pressed
                                                }

                                                Icon {
                                                    anchors.centerIn: parent
                                                    name: "x"
                                                    size: 12
                                                    color: closeMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                                                }

                                                MouseArea {
                                                    id: closeMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: toastSlot.triggerExit("dismiss")
                                                }
                                            }
                                        }

                                        UiText {
                                            width: parent.width
                                            visible: Boolean(toastSlot.modelData && toastSlot.modelData.summary)
                                            role: "title"
                                            text: toastSlot.modelData ? toastSlot.modelData.summary : ""
                                            color: Theme.textPrimary
                                            wrapMode: Text.WordWrap
                                            maximumLineCount: 2
                                            elide: Text.ElideRight
                                        }

                                        UiText {
                                            width: parent.width
                                            visible: Boolean(toastSlot.modelData && toastSlot.modelData.body)
                                            role: "caption"
                                            text: toastSlot.modelData ? toastSlot.modelData.body : ""
                                            color: Theme.textSecondary
                                            wrapMode: Text.WordWrap
                                            maximumLineCount: 4
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
