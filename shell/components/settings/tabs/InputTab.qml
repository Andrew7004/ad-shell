import QtQuick
import "../../../theme"
import "../../../i18n"
import "../../../services"
import "../../ui"
import ".."

Column {
    id: root

    width: parent ? parent.width : 0
    spacing: Theme.bentoSpacing

    property bool showAddLayout: false

    // Local slider mirrors so dragging is 180Hz-smooth and applies ONLY on release (anti-spam)
    property int draftDelay: SettingsService.kbRepeatDelay
    property int draftRate: SettingsService.kbRepeatRate
    property real draftSens: SettingsService.mouseSensitivity
    property bool draggingDelay: false
    property bool draggingRate: false
    property bool draggingSens: false

    Connections {
        target: SettingsService
        function onKbRepeatDelayChanged() {
            if (!root.draggingDelay) root.draftDelay = SettingsService.kbRepeatDelay;
        }
        function onKbRepeatRateChanged() {
            if (!root.draggingRate) root.draftRate = SettingsService.kbRepeatRate;
        }
        function onMouseSensitivityChanged() {
            if (!root.draggingSens) root.draftSens = SettingsService.mouseSensitivity;
        }
    }

    readonly property string primaryLayout: (SettingsService.kbLayouts && SettingsService.kbLayouts.length > 0)
        ? SettingsService.kbLayouts[0]
        : "us"

    readonly property var validVariantsForPrimary: {
        const lay = primaryLayout;
        if (lay === "us") {
            return [
                { val: "", label: Strings.settingsKbVariantDefault },
                { val: "intl", label: "intl" },
                { val: "altgr-intl", label: "altgr-intl" },
                { val: "colemak", label: "colemak" }
            ];
        }
        if (lay === "latam") {
            return [
                { val: "", label: Strings.settingsKbVariantDefault },
                { val: "deadtilde", label: "deadtilde" },
                { val: "nodeadkeys", label: "nodeadkeys" }
            ];
        }
        if (lay === "es") {
            return [
                { val: "", label: Strings.settingsKbVariantDefault },
                { val: "deadtilde", label: "deadtilde" },
                { val: "nodeadkeys", label: "nodeadkeys" },
                { val: "cat", label: "cat" }
            ];
        }
        if (lay === "br") {
            return [
                { val: "", label: Strings.settingsKbVariantDefault },
                { val: "nodeadkeys", label: "nodeadkeys" },
                { val: "abnt2", label: "abnt2" }
            ];
        }
        return [
            { val: "", label: Strings.settingsKbVariantDefault },
            { val: "nodeadkeys", label: "nodeadkeys" }
        ];
    }

    function addLayoutCode(code) {
        const clean = (code || "").trim().toLowerCase();
        if (clean.length === 0) {
            return;
        }
        const next = (SettingsService.kbLayouts || []).slice();
        if (next.indexOf(clean) === -1) {
            next.push(clean);
            SettingsService.applyInputPatch({ keyboard: { layouts: next } });
        }
        showAddLayout = false;
    }

    function removeLayoutAt(idx) {
        const cur = (SettingsService.kbLayouts || []).slice();
        if (cur.length <= 1 || idx < 0 || idx >= cur.length) {
            return;
        }
        cur.splice(idx, 1);
        const kbPatch = { layouts: cur };
        if (idx === 0 && SettingsService.kbVariant.length > 0) {
            kbPatch.variant = "";
        }
        SettingsService.applyInputPatch({ keyboard: kbPatch });
    }

    function promoteLayoutAt(idx) {
        const cur = (SettingsService.kbLayouts || []).slice();
        if (idx <= 0 || idx >= cur.length) {
            return;
        }
        const picked = cur.splice(idx, 1)[0];
        cur.unshift(picked);
        const kbPatch = { layouts: cur };
        if (SettingsService.kbVariant.length > 0) {
            kbPatch.variant = "";
        }
        SettingsService.applyInputPatch({ keyboard: kbPatch });
    }

    function formatSignedSens(val) {
        const rounded = Math.round(val * 10) / 10;
        const absStr = Math.abs(rounded).toFixed(1);
        if (rounded > 0) return "+" + absStr;
        if (rounded < 0) return "-" + absStr;
        return "0.0";
    }

    Component.onCompleted: SettingsService.loadInputConfig()

    // ========================================================================
    // Conditional inline validation error banner (umbriel config validate)
    // ========================================================================
    Rectangle {
        visible: SettingsService.inputValidationError.length > 0
        width: parent.width
        implicitHeight: errRow.implicitHeight + 14
        radius: Theme.radiusControl
        color: Theme.dangerSubtle
        border.width: Theme.borderWidth
        border.color: Theme.dangerBorder

        Row {
            id: errRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: 8
            spacing: 8

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "alert-circle"
                size: 14
                color: Theme.danger
            }

            UiText {
                width: parent.width - 46
                role: "micro"
                text: SettingsService.inputValidationError
                color: Theme.danger
                wrapMode: Text.WordWrap
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                height: 20
                radius: 5
                color: "transparent"

                StateOverlay {
                    hovered: errCloseMouse.containsMouse
                    pressed: errCloseMouse.pressed
                }

                Icon {
                    anchors.centerIn: parent
                    name: "x"
                    size: 12
                    color: Theme.danger
                }

                MouseArea {
                    id: errCloseMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SettingsService.clearInputError()
                }
            }
        }
    }

    // ========================================================================
    // Card 1: Keyboard ([input.keyboard])
    // ========================================================================
    BentoCard {
        pad: 10
        spacing: Theme.space2

        UiText {
            role: "micro"
            font.weight: Font.DemiBold
            text: Strings.settingsSectionKeyboard.toUpperCase()
            color: Theme.textMuted
        }

        // Active layouts list + Add selector
        Column {
            width: parent.width
            spacing: 6

            UiText {
                role: "body"
                text: Strings.settingsKbLayoutsLabel
                color: Theme.textPrimary
            }

            UiText {
                role: "micro"
                text: Strings.settingsKbLayoutsDesc
                color: Theme.textMuted
            }

            Flow {
                width: parent.width
                spacing: 4

                Repeater {
                    model: SettingsService.kbLayouts

                    delegate: Rectangle {
                        required property string modelData
                        required property int index
                        readonly property bool isPrimary: index === 0
                        readonly property bool canRemove: SettingsService.kbLayouts.length > 1

                        height: 26
                        implicitWidth: layChipRow.implicitWidth + 14
                        radius: Theme.bentoRowRadius
                        color: isPrimary ? Theme.surfaceActive : Theme.surfaceSecondary

                        StateOverlay {
                            hovered: !isPrimary && layChipMouse.containsMouse
                            pressed: !isPrimary && layChipMouse.pressed
                            activeSurface: isPrimary
                        }
                        border.width: Theme.borderWidth
                        border.color: isPrimary ? Theme.surfaceActive : Theme.railModuleBorder

                        Row {
                            id: layChipRow
                            anchors.centerIn: parent
                            spacing: 5

                            UiText {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "caption"
                                font.weight: isPrimary ? Font.DemiBold : Font.Medium
                                text: modelData
                                color: isPrimary ? Theme.textOnActive : Theme.textPrimary
                            }

                            Rectangle {
                                visible: canRemove
                                anchors.verticalCenter: parent.verticalCenter
                                width: 14
                                height: 14
                                radius: 4
                                color: "transparent"

                                StateOverlay {
                                    hovered: rmMouse.containsMouse
                                    pressed: rmMouse.pressed
                                    activeSurface: isPrimary
                                }

                                Icon {
                                    anchors.centerIn: parent
                                    name: "x"
                                    size: 10
                                    color: isPrimary ? Theme.textOnActiveMuted : Theme.textMuted
                                }

                                MouseArea {
                                    id: rmMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.removeLayoutAt(index)
                                }
                            }
                        }

                        MouseArea {
                            id: layChipMouse
                            anchors.fill: parent
                            anchors.rightMargin: canRemove ? 18 : 0
                            hoverEnabled: true
                            cursorShape: isPrimary ? Qt.ArrowCursor : Qt.PointingHandCursor
                            onClicked: {
                                if (!isPrimary) {
                                    root.promoteLayoutAt(index);
                                }
                            }
                        }
                    }
                }

                // + Add layout pill
                Rectangle {
                    height: 26
                    implicitWidth: addTxt.implicitWidth + 14
                    radius: Theme.bentoRowRadius
                    color: root.showAddLayout ? Theme.surfaceActive : Theme.surfaceSecondary

                    StateOverlay {
                        hovered: addMouse.containsMouse
                        pressed: addMouse.pressed
                        activeSurface: root.showAddLayout
                    }
                    border.width: Theme.borderWidth
                    border.color: root.showAddLayout ? Theme.surfaceActive : Theme.railModuleBorder

                    UiText {
                        id: addTxt
                        anchors.centerIn: parent
                        role: "caption"
                        font.weight: Font.Medium
                        text: "+ " + Strings.settingsKbAddLayout
                        color: root.showAddLayout ? Theme.textOnActive : Theme.textSecondary
                    }

                    MouseArea {
                        id: addMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.showAddLayout = !root.showAddLayout
                    }
                }
            }

            // Expandable quick layout picker + custom XKB input
            Rectangle {
                visible: root.showAddLayout
                width: parent.width
                height: visible ? (addBoxCol.implicitHeight + 12) : 0
                radius: Theme.radiusControl
                color: Theme.surfaceSecondary
                border.width: Theme.borderWidth
                border.color: Theme.railModuleBorder

                Column {
                    id: addBoxCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 6
                    spacing: 6

                    Flow {
                        width: parent.width
                        spacing: 4

                        Repeater {
                            model: ["latam", "us", "es", "br", "de", "fr", "it", "pt"]

                            delegate: Rectangle {
                                required property string modelData
                                height: 22
                                implicitWidth: qLayTxt.implicitWidth + 12
                                radius: 5
                                color: Theme.railModuleBg

                                StateOverlay {
                                    hovered: qLayMouse.containsMouse
                                    pressed: qLayMouse.pressed
                                }
                                border.width: Theme.borderWidth
                                border.color: Theme.railModuleBorder

                                UiText {
                                    id: qLayTxt
                                    anchors.centerIn: parent
                                    role: "micro"
                                    font.weight: Font.Medium
                                    text: modelData
                                    color: Theme.textPrimary
                                }

                                MouseArea {
                                    id: qLayMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.addLayoutCode(modelData)
                                }
                            }
                        }
                    }

                    TextField {
                        id: customLayoutField
                        width: parent.width
                        placeholder: Strings.settingsKbCustomPlaceholder
                        onAccepted: {
                            root.addLayoutCode(text);
                            text = "";
                        }
                    }
                }
            }
        }

        // Keyboard variant selector
        SettingsRow {
            objectName: "inp-variant"
            showDivider: true
            title: Strings.settingsKbVariantLabel

            Rectangle {
                height: 26
                implicitWidth: varRow.implicitWidth + 4
                radius: 7
                color: Theme.surfaceSecondary
                border.width: Theme.borderWidth
                border.color: Theme.railModuleBorder

                Row {
                    id: varRow
                    anchors.centerIn: parent
                    spacing: 2

                    Repeater {
                        model: root.validVariantsForPrimary

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: SettingsService.kbVariant === modelData.val
                            height: 22
                            implicitWidth: vTxt.implicitWidth + 12
                            radius: 5
                            color: active ? Theme.surfaceActive : "transparent"

                            StateOverlay {
                                hovered: vMouse.containsMouse
                                pressed: vMouse.pressed
                                activeSurface: active
                            }

                            UiText {
                                id: vTxt
                                anchors.centerIn: parent
                                role: "caption"
                                font.weight: active ? Font.DemiBold : Font.Medium
                                text: modelData.label
                                color: active ? Theme.textOnActive : Theme.textSecondary
                            }

                            MouseArea {
                                id: vMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SettingsService.applyInputPatch({ keyboard: { variant: modelData.val } })
                            }
                        }
                    }
                }
            }
        }

        // Layout switch shortcut (XKB grp:*)
        SettingsRow {
            objectName: "inp-toggle"
            showDivider: true
            title: Strings.settingsKbToggleLabel

            Rectangle {
                height: 26
                implicitWidth: togRow.implicitWidth + 4
                radius: 7
                color: Theme.surfaceSecondary
                border.width: Theme.borderWidth
                border.color: Theme.railModuleBorder

                Row {
                    id: togRow
                    anchors.centerIn: parent
                    spacing: 2

                    Repeater {
                        model: [
                            { val: "", label: Strings.settingsKbToggleNone },
                            { val: "grp:alt_shift_toggle", label: Strings.settingsKbToggleAltShift },
                            { val: "grp:win_space_toggle", label: Strings.settingsKbToggleWinSpace },
                            { val: "grp:caps_toggle", label: Strings.settingsKbToggleCaps }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: SettingsService.kbToggleOption === modelData.val
                            height: 22
                            implicitWidth: tTxt.implicitWidth + 10
                            radius: 5
                            color: active ? Theme.surfaceActive : "transparent"

                            StateOverlay {
                                hovered: tMouse.containsMouse
                                pressed: tMouse.pressed
                                activeSurface: active
                            }

                            UiText {
                                id: tTxt
                                anchors.centerIn: parent
                                role: "micro"
                                font.weight: active ? Font.DemiBold : Font.Medium
                                text: modelData.label
                                color: active ? Theme.textOnActive : Theme.textSecondary
                            }

                            MouseArea {
                                id: tMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SettingsService.applyInputPatch({ keyboard: { toggleOption: modelData.val } })
                            }
                        }
                    }
                }
            }
        }

        // Repeat Delay slider (150–600 ms, step 10, applies on release)
        SettingsRow {
            objectName: "inp-repeat"
            showDivider: true
            title: Strings.settingsKbRepeatDelayLabel

            Row {
                spacing: 8

                Item {
                    id: delayTrack
                    width: 150
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter

                    readonly property real ratio: Math.max(0, Math.min(1, (root.draftDelay - 150) / 450.0))

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 4
                        radius: 2
                        color: Theme.surfaceSecondary

                        Rectangle {
                            width: Math.round(parent.width * delayTrack.ratio)
                            height: parent.height
                            radius: 2
                            color: Theme.surfaceActive

                            Behavior on width {
                                enabled: !delayMouse.pressed && Theme.motionEnabled
                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    Item {
                        width: 10
                        height: 10
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, Math.round(parent.width * delayTrack.ratio) - 5))

                        Behavior on x {
                            enabled: !delayMouse.pressed && Theme.motionEnabled
                            NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            radius: 10
                            color: Theme.stateTint
                            opacity: delayMouse.pressed ? 0.14 : 0.0

                            Behavior on opacity {
                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 5
                            color: Theme.surfaceActive
                            transformOrigin: Item.Center
                            scale: Theme.motionEnabled
                                ? (delayMouse.pressed ? 1.32 : (delayMouse.containsMouse ? 1.18 : 1.0))
                                : 1.0

                            Behavior on scale {
                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    MouseArea {
                        id: delayMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        function updateFromX(mx) {
                            const r = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                            root.draftDelay = Math.round((150 + (r * 450)) / 10) * 10;
                        }
                        onPressed: function(mouse) {
                            root.draggingDelay = true;
                            updateFromX(mouse.x);
                        }
                        onPositionChanged: function(mouse) {
                            if (pressed) updateFromX(mouse.x);
                        }
                        onReleased: {
                            root.draggingDelay = false;
                            if (root.draftDelay !== SettingsService.kbRepeatDelay) {
                                SettingsService.applyInputPatch({ keyboard: { repeatDelay: root.draftDelay } });
                            }
                        }
                    }
                }

                UiText {
                    width: 48
                    horizontalAlignment: Text.AlignRight
                    anchors.verticalCenter: parent.verticalCenter
                    role: "caption"
                    tabular: true
                    font.weight: Font.DemiBold
                    text: root.draftDelay + " ms"
                    color: Theme.textPrimary
                }
            }
        }

        // Repeat Rate slider (15–60 cps, step 1, applies on release)
        SettingsRow {
            showDivider: true
            title: Strings.settingsKbRepeatRateLabel

            Row {
                spacing: 8

                Item {
                    id: rateTrack
                    width: 150
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter

                    readonly property real ratio: Math.max(0, Math.min(1, (root.draftRate - 15) / 45.0))

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 4
                        radius: 2
                        color: Theme.surfaceSecondary

                        Rectangle {
                            width: Math.round(parent.width * rateTrack.ratio)
                            height: parent.height
                            radius: 2
                            color: Theme.surfaceActive

                            Behavior on width {
                                enabled: !rateMouse.pressed && Theme.motionEnabled
                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    Item {
                        width: 10
                        height: 10
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, Math.round(parent.width * rateTrack.ratio) - 5))

                        Behavior on x {
                            enabled: !rateMouse.pressed && Theme.motionEnabled
                            NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            radius: 10
                            color: Theme.stateTint
                            opacity: rateMouse.pressed ? 0.14 : 0.0

                            Behavior on opacity {
                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 5
                            color: Theme.surfaceActive
                            transformOrigin: Item.Center
                            scale: Theme.motionEnabled
                                ? (rateMouse.pressed ? 1.32 : (rateMouse.containsMouse ? 1.18 : 1.0))
                                : 1.0

                            Behavior on scale {
                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    MouseArea {
                        id: rateMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        function updateFromX(mx) {
                            const r = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                            root.draftRate = Math.round(15 + (r * 45));
                        }
                        onPressed: function(mouse) {
                            root.draggingRate = true;
                            updateFromX(mouse.x);
                        }
                        onPositionChanged: function(mouse) {
                            if (pressed) updateFromX(mouse.x);
                        }
                        onReleased: {
                            root.draggingRate = false;
                            if (root.draftRate !== SettingsService.kbRepeatRate) {
                                SettingsService.applyInputPatch({ keyboard: { repeatRate: root.draftRate } });
                            }
                        }
                    }
                }

                UiText {
                    width: 48
                    horizontalAlignment: Text.AlignRight
                    anchors.verticalCenter: parent.verticalCenter
                    role: "caption"
                    tabular: true
                    font.weight: Font.DemiBold
                    text: root.draftRate + " cps"
                    color: Theme.textPrimary
                }
            }
        }

        // Quick typing test input
        TextField {
            width: parent.width
            placeholder: Strings.settingsKbTestPlaceholder
        }
    }

    // ========================================================================
    // Card 2: Mouse / Pointer ([input.mouse])
    // ========================================================================
    BentoCard {
        pad: 10
        spacing: Theme.space2

        UiText {
            role: "micro"
            font.weight: Font.DemiBold
            text: Strings.settingsSectionMouse.toUpperCase()
            color: Theme.textMuted
        }

        // Sensitivity (-1.0 to +1.0, step 0.1, quick 0.0 reset pill, applies on release)
        SettingsRow {
            objectName: "inp-mouse-sens"
            title: Strings.settingsMouseSensLabel

            Row {
                spacing: 8

                Rectangle {
                    visible: Math.abs(root.draftSens) > 0.04
                    anchors.verticalCenter: parent.verticalCenter
                    height: 20
                    implicitWidth: 30
                    radius: 5
                    color: Theme.surfaceSecondary

                    StateOverlay {
                        hovered: zeroMouse.containsMouse
                        pressed: zeroMouse.pressed
                    }
                    border.width: Theme.borderWidth
                    border.color: Theme.railModuleBorder

                    UiText {
                        anchors.centerIn: parent
                        role: "micro"
                        tabular: true
                        text: "0.0"
                        color: Theme.textSecondary
                    }

                    MouseArea {
                        id: zeroMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.draftSens = 0.0;
                            SettingsService.applyInputPatch({ mouse: { sensitivity: 0.0 } });
                        }
                    }
                }

                Item {
                    id: sensTrack
                    width: 150
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter

                    readonly property real ratio: Math.max(0, Math.min(1, (root.draftSens + 1.0) / 2.0))

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 4
                        radius: 2
                        color: Theme.surfaceSecondary

                        Rectangle {
                            width: Math.round(parent.width * sensTrack.ratio)
                            height: parent.height
                            radius: 2
                            color: Theme.surfaceActive

                            Behavior on width {
                                enabled: !sensMouse.pressed && Theme.motionEnabled
                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    Item {
                        width: 10
                        height: 10
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, Math.round(parent.width * sensTrack.ratio) - 5))

                        Behavior on x {
                            enabled: !sensMouse.pressed && Theme.motionEnabled
                            NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            radius: 10
                            color: Theme.stateTint
                            opacity: sensMouse.pressed ? 0.14 : 0.0

                            Behavior on opacity {
                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 5
                            color: Theme.surfaceActive
                            transformOrigin: Item.Center
                            scale: Theme.motionEnabled
                                ? (sensMouse.pressed ? 1.32 : (sensMouse.containsMouse ? 1.18 : 1.0))
                                : 1.0

                            Behavior on scale {
                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    MouseArea {
                        id: sensMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        function updateFromX(mx) {
                            const r = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                            root.draftSens = Math.round((-1.0 + (r * 2.0)) * 10) / 10;
                        }
                        onPressed: function(mouse) {
                            root.draggingSens = true;
                            updateFromX(mouse.x);
                        }
                        onPositionChanged: function(mouse) {
                            if (pressed) updateFromX(mouse.x);
                        }
                        onReleased: {
                            root.draggingSens = false;
                            if (Math.abs(root.draftSens - SettingsService.mouseSensitivity) >= 0.05) {
                                SettingsService.applyInputPatch({ mouse: { sensitivity: root.draftSens } });
                            }
                        }
                    }
                }

                UiText {
                    width: 36
                    horizontalAlignment: Text.AlignRight
                    anchors.verticalCenter: parent.verticalCenter
                    role: "caption"
                    tabular: true
                    font.weight: Font.DemiBold
                    text: root.formatSignedSens(root.draftSens)
                    color: Theme.textPrimary
                }
            }
        }

        // Acceleration profile (flat | adaptive)
        SettingsRow {
            objectName: "inp-mouse-accel"
            showDivider: true
            title: Strings.settingsMouseAccelLabel

            SegmentedControl {
                model: [
                    { value: "flat", label: Strings.settingsMouseAccelFlat },
                    { value: "adaptive", label: Strings.settingsMouseAccelAdaptive }
                ]
                currentValue: SettingsService.mouseAccelProfile
                textRole: "caption"
                horizontalPad: 7
                onSelected: function(val) { SettingsService.applyInputPatch({ mouse: { accelProfile: val } }); }
            }
        }

        // Natural scroll
        SettingsRow {
            objectName: "inp-mouse-scroll"
            showDivider: true
            title: Strings.settingsMouseNatScrollLabel

            CeramicSwitch {
                checked: SettingsService.mouseNaturalScroll
                onToggled: function(nextVal) {
                    SettingsService.applyInputPatch({ mouse: { naturalScroll: nextVal } });
                }
            }
        }

        // Left-handed mode
        SettingsRow {
            showDivider: true
            title: Strings.settingsMouseLeftHandedLabel

            CeramicSwitch {
                checked: SettingsService.mouseLeftHanded
                onToggled: function(nextVal) {
                    SettingsService.applyInputPatch({ mouse: { leftHanded: nextVal } });
                }
            }
        }
    }

    // ========================================================================
    // Card 3: Touchpad ([input.touchpad] — strictly conditional on hardware)
    // ========================================================================
    BentoCard {
        visible: SettingsService.hasTouchpad
        pad: 10
        spacing: Theme.space2

        UiText {
            role: "micro"
            font.weight: Font.DemiBold
            text: Strings.settingsSectionTouchpad.toUpperCase()
            color: Theme.textMuted
        }

        SettingsRow {
            title: Strings.settingsTpEnabledLabel
            CeramicSwitch {
                checked: SettingsService.touchpadEnabled
                onToggled: function(nextVal) {
                    SettingsService.applyInputPatch({ touchpad: { enabled: nextVal } });
                }
            }
        }

        SettingsRow {
            showDivider: true
            title: Strings.settingsTpTapLabel
            CeramicSwitch {
                checked: SettingsService.touchpadTap
                onToggled: function(nextVal) {
                    SettingsService.applyInputPatch({ touchpad: { tap: nextVal } });
                }
            }
        }

        SettingsRow {
            showDivider: true
            title: Strings.settingsMouseNatScrollLabel
            CeramicSwitch {
                checked: SettingsService.touchpadNaturalScroll
                onToggled: function(nextVal) {
                    SettingsService.applyInputPatch({ touchpad: { naturalScroll: nextVal } });
                }
            }
        }

        SettingsRow {
            showDivider: true
            title: Strings.settingsTpDwtLabel
            CeramicSwitch {
                checked: SettingsService.touchpadDisableWhileTyping
                onToggled: function(nextVal) {
                    SettingsService.applyInputPatch({ touchpad: { disableWhileTyping: nextVal } });
                }
            }
        }
    }
}
