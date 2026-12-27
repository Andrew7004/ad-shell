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

    readonly property var selectedOutput: {
        const list = SettingsService.displayOutputs || [];
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].name === SettingsService.selectedOutputName) {
                return list[i];
            }
        }
        return list.length > 0 ? list[0] : null;
    }

    readonly property string curResolution: selectedOutput ? (selectedOutput.resolution || "") : ""
    readonly property string curMode: selectedOutput ? (selectedOutput.mode || "") : ""
    readonly property int curHz: selectedOutput ? Number(selectedOutput.hz || 60) : 60
    readonly property real curScale: selectedOutput ? Number(selectedOutput.scale || 1.0) : 1.0
    readonly property string curTransform: selectedOutput ? (selectedOutput.transform || "normal") : "normal"
    readonly property string curVrr: selectedOutput ? (selectedOutput.vrr || "disabled") : "disabled"
    readonly property string curHdr: selectedOutput ? (selectedOutput.hdr || "off") : "off"
    readonly property int curSdrWhite: selectedOutput ? Math.round(Number(selectedOutput.sdrWhite || 203)) : 203

    // Local slider mirror only for sdr_white dragging (applies on release)
    property int dragSdrWhite: curSdrWhite
    property bool draggingSdr: false

    onCurSdrWhiteChanged: {
        if (!draggingSdr) {
            dragSdrWhite = curSdrWhite;
        }
    }

    readonly property var topResolutions: {
        if (!selectedOutput || !Array.isArray(selectedOutput.resolutions)) {
            return [];
        }
        const all = selectedOutput.resolutions;
        const preferred = ["3840x2160", "3440x1440", "2560x1440", "1920x1200", "1920x1080", "1280x720"];
        const out = [];
        if (curResolution.length > 0 && all.indexOf(curResolution) !== -1) {
            out.push(curResolution);
        }
        for (let i = 0; i < preferred.length; ++i) {
            if (all.indexOf(preferred[i]) !== -1 && out.indexOf(preferred[i]) === -1) {
                out.push(preferred[i]);
            }
            if (out.length >= 4) break;
        }
        for (let j = 0; j < all.length && out.length < 4; ++j) {
            if (out.indexOf(all[j]) === -1) out.push(all[j]);
        }
        return out;
    }

    readonly property var ratesForCurRes: {
        if (!selectedOutput || !selectedOutput.modesByResolution) {
            return [];
        }
        return selectedOutput.modesByResolution[curResolution] || [];
    }

    function applyPatch(fields, requireConfirm) {
        if (!selectedOutput) {
            return;
        }
        const payload = Object.assign({ name: selectedOutput.name }, fields);
        SettingsService.applyDisplayChange(payload, requireConfirm);
    }

    function applyResolution(res) {
        if (!selectedOutput || res === curResolution) {
            return;
        }
        const modes = (selectedOutput.modesByResolution && selectedOutput.modesByResolution[res])
            ? selectedOutput.modesByResolution[res]
            : [];
        if (modes.length === 0) {
            return;
        }
        // Keep current refresh rate if valid for the new resolution; otherwise pick highest
        let chosen = modes[0];
        for (let i = 0; i < modes.length; ++i) {
            if (modes[i].hz === curHz) {
                chosen = modes[i];
                break;
            }
        }
        applyPatch({ mode: chosen.mode });
    }

    Component.onCompleted: SettingsService.loadDisplayConfig()

    // ========================================================================
    // 15-second confirm-or-revert safety banner (driven by SettingsService singleton)
    // ========================================================================
    Rectangle {
        id: revertBanner
        readonly property bool shown: SettingsService.displayRevertPending
        visible: opacity > 0.01
        width: parent.width
        implicitHeight: shown ? (revRow.implicitHeight + 16) : 0
        height: implicitHeight
        radius: Theme.radiusControl
        color: Theme.warningSubtle
        border.width: Theme.borderWidth
        border.color: Theme.warningBorder
        opacity: shown ? 1.0 : 0.0
        clip: true

        transform: Translate {
            y: revertBanner.shown ? 0 : -4
            Behavior on y {
                NumberAnimation { duration: Theme.animInlineSwap; easing.type: Easing.OutCubic }
            }
        }

        Behavior on opacity {
            NumberAnimation { duration: Theme.animInlineSwap; easing.type: Easing.OutCubic }
        }

        Item {
            id: revRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: 8
            implicitHeight: Math.max(revTextCol.implicitHeight, revBtns.implicitHeight)

            Column {
                id: revTextCol
                anchors.left: parent.left
                anchors.right: revBtns.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                UiText {
                    width: parent.width
                    role: "body"
                    font.weight: Font.DemiBold
                    text: Strings.settingsDisplayRevertTitle
                    color: Theme.warning
                    elide: Text.ElideRight
                }

                UiText {
                    width: parent.width
                    role: "micro"
                    tabular: true
                    text: Strings.settingsDisplayRevertSubtitle + " " + SettingsService.displayRevertSeconds + " s..."
                    color: Theme.textSecondary
                    wrapMode: Text.WordWrap
                }
            }

            Row {
                id: revBtns
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                ActionButton {
                    size: "small"
                    text: Strings.settingsDisplayRevertBtn
                    onClicked: SettingsService.revertDisplayConfig()
                }

                ActionButton {
                    size: "small"
                    variant: "primary"
                    text: Strings.settingsDisplayKeepBtn
                    onClicked: SettingsService.confirmDisplayConfig()
                }
            }
        }
    }

    // ========================================================================
    // Validation error banner (conditional)
    // ========================================================================
    Rectangle {
        visible: SettingsService.displayValidationError.length > 0
        width: parent.width
        implicitHeight: dErrRow.implicitHeight + 14
        radius: Theme.radiusControl
        color: Theme.dangerSubtle
        border.width: Theme.borderWidth
        border.color: Theme.dangerBorder

        Row {
            id: dErrRow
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
                text: SettingsService.displayValidationError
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
                    hovered: dErrClose.containsMouse
                    pressed: dErrClose.pressed
                }

                Icon {
                    anchors.centerIn: parent
                    name: "x"
                    size: 12
                    color: Theme.danger
                }

                MouseArea {
                    id: dErrClose
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SettingsService.clearDisplayError()
                }
            }
        }
    }

    // ========================================================================
    // Card 1: Detected Output Diagram + Mode, Scale & Transform (immediate apply)
    // ========================================================================
    BentoCard {
        pad: 10
        spacing: Theme.space2

        UiText {
            role: "micro"
            font.weight: Font.DemiBold
            text: Strings.settingsSectionOutput.toUpperCase()
            color: Theme.textMuted
        }

        // Clean monitor selector row (no double-nested bordered box)
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8

            Repeater {
                model: SettingsService.displayOutputs

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isSelected: root.selectedOutput && root.selectedOutput.name === modelData.name

                    width: 172
                    height: 52
                    radius: Theme.radiusControl
                    color: Theme.surfaceSecondary
                    border.width: isSelected ? 2 : 0
                    border.color: isSelected ? Theme.accent : "transparent"

                    Column {
                        anchors.centerIn: parent
                        spacing: 1

                        UiText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            role: "body"
                            font.weight: Font.Bold
                            text: modelData.name
                            color: Theme.textPrimary
                        }

                        UiText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            role: "micro"
                            tabular: true
                            text: modelData.resolution.replace("x", "×") + " · " + modelData.hz + " Hz"
                            color: Theme.textSecondary
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SettingsService.selectedOutputName = modelData.name
                    }
                }
            }
        }

        // Resolution selector (immediate apply)
        SettingsRow {
            objectName: "disp-res"
            showDivider: true
            title: Strings.settingsDisplayResLabel

            SegmentedControl {
                model: root.topResolutions.map(function(r) { return { value: r, label: r.replace("x", "×") }; })
                currentValue: root.curResolution
                textRole: "caption"
                tabular: true
                horizontalPad: 6
                onSelected: function(val) { root.applyResolution(val); }
            }
        }

        // Refresh rate selector (immediate apply)
        SettingsRow {
            objectName: "disp-hz"
            showDivider: true
            title: Strings.settingsDisplayHzLabel

            SegmentedControl {
                model: root.ratesForCurRes.map(function(m) { return { value: m.mode, label: m.hz + " Hz" }; })
                currentValue: root.curMode
                textRole: "caption"
                tabular: true
                horizontalPad: 6
                onSelected: function(val) { root.applyPatch({ mode: val }); }
            }
        }

        // Scale (immediate apply)
        SettingsRow {
            objectName: "disp-scale"
            showDivider: true
            title: Strings.settingsDisplayScaleLabel

            SegmentedControl {
                model: [
                    { value: 1.0, label: "1×" },
                    { value: 1.25, label: "1.25×" },
                    { value: 1.5, label: "1.5×" },
                    { value: 2.0, label: "2×" }
                ]
                currentValue: root.curScale
                textRole: "caption"
                tabular: true
                horizontalPad: 6
                onSelected: function(val) { root.applyPatch({ scale: val }); }
            }
        }

        // Transform / Rotation (immediate apply)
        SettingsRow {
            objectName: "disp-transform"
            showDivider: true
            title: Strings.settingsDisplayTransformLabel

            SegmentedControl {
                model: [
                    { value: "normal", label: Strings.settingsDisplayTransformNormal },
                    { value: "90", label: "90°" },
                    { value: "180", label: "180°" },
                    { value: "270", label: "270°" }
                ]
                currentValue: root.curTransform
                textRole: "caption"
                tabular: true
                horizontalPad: 6
                onSelected: function(val) { root.applyPatch({ transform: val }); }
            }
        }
    }

    // ========================================================================
    // Card 2: Color & Adaptive Sync (immediate apply; sdr_white on release)
    // ========================================================================
    BentoCard {
        pad: 10
        spacing: Theme.space2

        UiText {
            role: "micro"
            font.weight: Font.DemiBold
            text: Strings.settingsSectionColorSync.toUpperCase()
            color: Theme.textMuted
        }

        // VRR (immediate apply)
        SettingsRow {
            objectName: "disp-vrr"
            title: Strings.settingsDisplayVrrLabel

            SegmentedControl {
                model: [
                    { value: "disabled", label: Strings.settingsDisplayVrrOff },
                    { value: "fullscreen", label: Strings.settingsDisplayVrrFullscreen },
                    { value: "always", label: Strings.settingsDisplayVrrAlways }
                ]
                currentValue: root.curVrr
                textRole: "caption"
                horizontalPad: 6
                onSelected: function(val) { root.applyPatch({ vrr: val }); }
            }
        }

        // HDR switch (immediate apply)
        SettingsRow {
            objectName: "disp-hdr"
            showDivider: true
            title: Strings.settingsDisplayHdrLabel
            description: Strings.settingsDisplayHdrDesc

            CeramicSwitch {
                checked: root.curHdr === "on"
                onToggled: function(nextVal) {
                    root.applyPatch({ hdr: nextVal ? "on" : "off" });
                }
            }
        }

        // sdr_white slider (live label while dragging; applies on release)
        SettingsRow {
            objectName: "disp-sdr"
            showDivider: true
            title: Strings.settingsDisplaySdrWhiteLabel

            Row {
                spacing: 8
                opacity: root.curHdr === "on" ? 1.0 : 0.4

                Item {
                    id: sdrTrack
                    width: 150
                    height: 20
                    anchors.verticalCenter: parent.verticalCenter

                    readonly property real ratio: Math.max(0, Math.min(1, (root.dragSdrWhite - 80) / 320.0))

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 4
                        radius: 2
                        color: Theme.surfaceSecondary

                        Rectangle {
                            width: Math.round(parent.width * sdrTrack.ratio)
                            height: parent.height
                            radius: 2
                            color: Theme.accent

                            Behavior on width {
                                enabled: !sdrMouse.pressed && Theme.motionEnabled
                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    Item {
                        width: 10
                        height: 10
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, Math.round(parent.width * sdrTrack.ratio) - 5))

                        Behavior on x {
                            enabled: !sdrMouse.pressed && Theme.motionEnabled
                            NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            radius: 10
                            color: Theme.stateTint
                            opacity: sdrMouse.pressed ? 0.14 : 0.0

                            Behavior on opacity {
                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: 5
                            color: Theme.accent
                            transformOrigin: Item.Center
                            scale: Theme.motionEnabled && sdrMouse.enabled
                                ? (sdrMouse.pressed ? 1.32 : (sdrMouse.containsMouse ? 1.18 : 1.0))
                                : 1.0

                            Behavior on scale {
                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    MouseArea {
                        id: sdrMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: root.curHdr === "on"
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        function updateSdr(mx) {
                            const r = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                            root.dragSdrWhite = Math.round((80 + (r * 320)) / 5) * 5;
                        }
                        onPressed: function(mouse) {
                            root.draggingSdr = true;
                            updateSdr(mouse.x);
                        }
                        onPositionChanged: function(mouse) {
                            if (pressed) updateSdr(mouse.x);
                        }
                        onReleased: {
                            root.draggingSdr = false;
                            if (root.dragSdrWhite !== root.curSdrWhite) {
                                root.applyPatch({ sdrWhite: root.dragSdrWhite }, false);
                            }
                        }
                    }
                }

                UiText {
                    width: 54
                    horizontalAlignment: Text.AlignRight
                    anchors.verticalCenter: parent.verticalCenter
                    role: "caption"
                    tabular: true
                    font.weight: Font.DemiBold
                    text: root.dragSdrWhite + " nits"
                    color: Theme.textPrimary
                }
            }
        }
    }
}
