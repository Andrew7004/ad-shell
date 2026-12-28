import QtQuick
import QtQuick.Controls
import "../../../theme"
import "../../../i18n"
import "../../../services"
import "../../ui"
import ".."

Column {
    id: root

    width: parent ? parent.width : 0
    spacing: Theme.bentoSpacing

    property string kbFilter: ""
    property bool editorOpen: false
    property string editingOldCombo: ""
    property string previousDraftCombo: ""
    property string draftCombo: ""
    property string draftTitle: ""
    property string draftAction: ""
    property var heldModifiers: []
    property bool confirmDelete: false
    property bool showAddAutostart: false

    readonly property bool isRecordingKeybind: SettingsService.recordingKeybind

    readonly property var draftParts: {
        const canon = SettingsService.canonicalCombo(draftCombo || "");
        return canon.length > 0 ? canon.split("+") : [];
    }

    readonly property bool hasMainKey: {
        if (draftParts.length === 0) return false;
        const last = draftParts[draftParts.length - 1];
        return last !== "Super" && last !== "Ctrl" && last !== "Alt" && last !== "Shift";
    }

    readonly property var filteredKeybinds: {
        const list = SettingsService.keybindsList || [];
        const q = kbFilter.trim().toLowerCase();
        return list.filter(function(item) {
            if (!item) return false;
            // Hide the shortcut currently being edited so it does not duplicate under the editor
            if (root.editorOpen && root.editingOldCombo.length > 0 && item.combo === root.editingOldCombo) {
                return false;
            }
            if (q.length === 0) {
                return true;
            }
            return (item.combo || "").toLowerCase().indexOf(q) !== -1
                || (item.action || "").toLowerCase().indexOf(q) !== -1
                || (item.title || "").toLowerCase().indexOf(q) !== -1;
        });
    }

    readonly property string conflictAction: {
        if (draftCombo.length === 0) {
            return "";
        }
        return SettingsService.findKeybindConflict(draftCombo, editingOldCombo);
    }

    readonly property bool canSave: hasMainKey
        && draftAction.trim().length > 0
        && conflictAction.length === 0

    function openEditor(combo, action, title) {
        editingOldCombo = combo || "";
        draftCombo = SettingsService.canonicalCombo(combo || "");
        previousDraftCombo = draftCombo;
        draftTitle = title || "";
        draftAction = action || "";
        heldModifiers = [];
        confirmDelete = false;
        SettingsService.clearShortcutsError();
        editorOpen = true;
        startCapturing();
    }

    function closeEditor() {
        stopCapturing();
        editorOpen = false;
        editingOldCombo = "";
        draftTitle = "";
        heldModifiers = [];
        confirmDelete = false;
    }

    function clearDraftCombo() {
        draftCombo = "";
        heldModifiers = [];
        startCapturing();
    }

    function startCapturing() {
        previousDraftCombo = draftCombo;
        heldModifiers = [];
        SettingsService.recordingKeybind = true;
        recorderTrap.forceActiveFocus();
    }

    function stopCapturing() {
        heldModifiers = [];
        SettingsService.recordingKeybind = false;
    }

    function _modifiersFromEvent(event, extraKey) {
        const mods = [];
        const m = event.modifiers;
        if ((m & Qt.MetaModifier) || extraKey === Qt.Key_Meta || extraKey === Qt.Key_Super_L || extraKey === Qt.Key_Super_R) {
            mods.push("Super");
        }
        if ((m & Qt.ControlModifier) || extraKey === Qt.Key_Control) {
            mods.push("Ctrl");
        }
        if ((m & Qt.AltModifier) || extraKey === Qt.Key_Alt) {
            mods.push("Alt");
        }
        if ((m & Qt.ShiftModifier) || extraKey === Qt.Key_Shift) {
            mods.push("Shift");
        }
        return mods;
    }

    function _modifiersOnRelease(event, releasedKey) {
        const mods = [];
        const m = event.modifiers;
        if ((m & Qt.MetaModifier) && releasedKey !== Qt.Key_Meta && releasedKey !== Qt.Key_Super_L && releasedKey !== Qt.Key_Super_R) {
            mods.push("Super");
        }
        if ((m & Qt.ControlModifier) && releasedKey !== Qt.Key_Control) {
            mods.push("Ctrl");
        }
        if ((m & Qt.AltModifier) && releasedKey !== Qt.Key_Alt) {
            mods.push("Alt");
        }
        if ((m & Qt.ShiftModifier) && releasedKey !== Qt.Key_Shift) {
            mods.push("Shift");
        }
        return mods;
    }

    function qtKeyToUmbrielName(event) {
        const key = event.key;
        const mods = event.modifiers;
        const scan = event.nativeScanCode;
        // Preserve base digit keys 1..0 when Shift is held (regardless of ES/LatAm/US layout)
        if ((mods & Qt.ShiftModifier) && scan >= 10 && scan <= 19) {
            return scan === 19 ? "0" : String(scan - 9);
        }
        if (key === Qt.Key_Escape) return "Escape";
        if (key === Qt.Key_Return || key === Qt.Key_Enter) return "Return";
        if (key === Qt.Key_Space) return "Space";
        if (key === Qt.Key_Tab || key === Qt.Key_Backtab) return "Tab";
        if (key === Qt.Key_Backspace) return "BackSpace";
        if (key === Qt.Key_Delete) return "Delete";
        if (key === Qt.Key_Print) return "Print";
        if (key === Qt.Key_Home) return "Home";
        if (key === Qt.Key_End) return "End";
        if (key === Qt.Key_PageUp) return "Page_Up";
        if (key === Qt.Key_PageDown) return "Page_Down";
        if (key === Qt.Key_Insert) return "Insert";
        if (key === Qt.Key_Left) return "Left";
        if (key === Qt.Key_Right) return "Right";
        if (key === Qt.Key_Up) return "Up";
        if (key === Qt.Key_Down) return "Down";
        if (key === Qt.Key_Minus) return "Minus";
        if (key === Qt.Key_Equal) return "Equal";
        if (key === Qt.Key_Comma) return "Comma";
        if (key === Qt.Key_Period) return "Period";
        if (key === Qt.Key_Slash) return "Slash";
        if (key === Qt.Key_Backslash) return "Backslash";
        if (key === Qt.Key_VolumeUp) return "XF86AudioRaiseVolume";
        if (key === Qt.Key_VolumeDown) return "XF86AudioLowerVolume";
        if (key === Qt.Key_VolumeMute) return "XF86AudioMute";
        if (key === Qt.Key_MediaPlay) return "XF86AudioPlay";
        if (key === Qt.Key_MediaPause) return "XF86AudioPause";
        if (key === Qt.Key_MediaNext) return "XF86AudioNext";
        if (key === Qt.Key_MediaPrevious) return "XF86AudioPrev";
        if (key === Qt.Key_MonBrightnessUp) return "XF86MonBrightnessUp";
        if (key === Qt.Key_MonBrightnessDown) return "XF86MonBrightnessDown";
        if (key >= Qt.Key_F1 && key <= Qt.Key_F24) return "F" + (key - Qt.Key_F1 + 1);
        if (key >= Qt.Key_A && key <= Qt.Key_Z) return String.fromCharCode(key);
        if (key >= Qt.Key_0 && key <= Qt.Key_9) return String.fromCharCode(key);
        const clean = (event.text || "").trim();
        return clean.length === 1 ? clean.toUpperCase() : "";
    }

    property int editingAutostartIndex: -1

    function toggleAutostartAt(idx, enabled) {
        const next = (SettingsService.autostartList || []).map(function(it, i) {
            return { cmd: it.cmd, enabled: i === idx ? enabled : it.enabled };
        });
        SettingsService.updateAutostart(next);
    }

    function editAutostartAt(idx, rawCmd) {
        const cmd = (rawCmd || "").trim();
        editingAutostartIndex = -1;
        if (cmd.length === 0) {
            return;
        }
        const cur = SettingsService.autostartList || [];
        if (idx < 0 || idx >= cur.length || cur[idx].cmd === cmd) {
            return;
        }
        const next = cur.map(function(it, i) {
            return { cmd: i === idx ? cmd : it.cmd, enabled: it.enabled };
        });
        SettingsService.updateAutostart(next);
    }

    function removeAutostartAt(idx) {
        editingAutostartIndex = -1;
        const next = (SettingsService.autostartList || []).filter(function(_, i) {
            return i !== idx;
        });
        SettingsService.updateAutostart(next);
    }

    function addAutostartCmd(rawCmd) {
        const cmd = (rawCmd || "").trim();
        if (cmd.length === 0) {
            return;
        }
        editingAutostartIndex = -1;
        const next = (SettingsService.autostartList || []).map(function(it) {
            return { cmd: it.cmd, enabled: it.enabled };
        });
        next.push({ cmd: cmd, enabled: true });
        SettingsService.updateAutostart(next);
        showAddAutostart = false;
    }

    Connections {
        target: SettingsService
        function onKeybindSaved() {
            if (root.editorOpen) {
                root.closeEditor();
            }
        }
        function onRecordingKeybindChanged() {
            if (!SettingsService.recordingKeybind) {
                root.heldModifiers = [];
            }
        }
    }

    Component.onCompleted: SettingsService.loadShortcutsConfig()
    Component.onDestruction: SettingsService.recordingKeybind = false

    // Exclusive focus trap active strictly while recordingKeybind === true
    FocusScope {
        id: recorderScope
        width: 0
        height: 0
        focus: SettingsService.recordingKeybind

        Item {
            id: recorderTrap
            focus: true

            Keys.onPressed: function(event) {
                if (!SettingsService.recordingKeybind) {
                    return;
                }
                // Consume ALL keys (Tab, Backtab, Return, Space, arrows, etc.)
                event.accepted = true;

                const isModKey = (
                    event.key === Qt.Key_Control || event.key === Qt.Key_Shift ||
                    event.key === Qt.Key_Alt || event.key === Qt.Key_Meta ||
                    event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R
                );
                if (isModKey) {
                    root.heldModifiers = root._modifiersFromEvent(event, event.key);
                    return;
                }
                if (event.key === Qt.Key_AltGr || event.key === Qt.Key_CapsLock) {
                    return;
                }

                const activeMods = root._modifiersFromEvent(event, 0);

                // Bare Esc cancels capture and restores previous combo without closing SettingsWindow
                if (event.key === Qt.Key_Escape && activeMods.length === 0) {
                    root.draftCombo = root.previousDraftCombo;
                    root.stopCapturing();
                    return;
                }

                // Bare BackSpace clears the current draft combo
                if (event.key === Qt.Key_Backspace && activeMods.length === 0) {
                    root.draftCombo = "";
                    root.heldModifiers = [];
                    return;
                }

                const keyName = root.qtKeyToUmbrielName(event);
                if (keyName.length === 0) {
                    return;
                }

                const fullCombo = activeMods.concat([keyName]).join("+");
                root.draftCombo = SettingsService.canonicalCombo(fullCombo);
                root.stopCapturing();
            }

            Keys.onReleased: function(event) {
                if (!SettingsService.recordingKeybind) {
                    return;
                }
                event.accepted = true;
                if (
                    event.key === Qt.Key_Control || event.key === Qt.Key_Shift ||
                    event.key === Qt.Key_Alt || event.key === Qt.Key_Meta ||
                    event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R
                ) {
                    root.heldModifiers = root._modifiersOnRelease(event, event.key);
                }
            }
        }
    }

    // ========================================================================
    // Validation error banner (conditional)
    // ========================================================================
    Rectangle {
        visible: SettingsService.shortcutsValidationError.length > 0
        width: parent.width
        implicitHeight: sErrRow.implicitHeight + 14
        radius: Theme.radiusControl
        color: Theme.dangerSubtle
        border.width: Theme.borderWidth
        border.color: Theme.dangerBorder

        Row {
            id: sErrRow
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
                text: SettingsService.shortcutsValidationError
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
                    hovered: sErrClose.containsMouse
                    pressed: sErrClose.pressed
                }

                Icon {
                    anchors.centerIn: parent
                    name: "x"
                    size: 12
                    color: Theme.danger
                }

                MouseArea {
                    id: sErrClose
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SettingsService.clearShortcutsError()
                }
            }
        }
    }

    // ========================================================================
    // Card 1: Umbriel Keybinds ([keybinds]) + Inline Keybind Recorder
    // ========================================================================
    BentoCard {
        objectName: "kb-shortcuts"
        pad: 10
        spacing: Theme.space2

        // Header: title + compact filter + New button
        Item {
            width: parent.width
            height: 26

            UiText {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                role: "micro"
                font.weight: Font.DemiBold
                text: Strings.settingsSectionKeybinds.toUpperCase()
                color: Theme.textMuted
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 164
                    height: 26
                    radius: Theme.bentoRowRadius
                    color: Theme.surfaceSecondary
                    border.width: kbSearchInput.activeFocus ? 1.5 : Theme.borderWidth
                    border.color: kbSearchInput.activeFocus ? Theme.accent : Theme.railModuleBorder

                    UiText {
                        visible: kbSearchInput.text.length === 0
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        role: "micro"
                        text: Strings.settingsKbFilterPlaceholder
                        color: Theme.textMuted
                    }

                    TextInput {
                        id: kbSearchInput
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        enabled: !SettingsService.recordingKeybind
                        renderType: Theme.fontRenderType
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeXs
                        clip: true
                        onTextChanged: root.kbFilter = text
                    }
                }

                ActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    size: "small"
                    text: "+ " + Strings.settingsKbNewBtn
                    onClicked: root.openEditor("", "", "")
                }
            }
        }

        // Direct single-stroke GNOME/KDE-style Shortcut Recorder
        Rectangle {
            id: inlineEditorBox
            visible: root.editorOpen
            width: parent.width
            implicitHeight: edCol.implicitHeight + 16
            radius: Theme.radiusControl
            color: Theme.surfaceSecondary
            border.width: Theme.borderWidth
            border.color: root.conflictAction.length > 0
                ? Theme.dangerBorder
                : (SettingsService.recordingKeybind ? Theme.accent : Theme.railModuleBorder)
            opacity: root.editorOpen ? 1.0 : 0.0

            property real animY: 0
            transform: Translate { y: inlineEditorBox.animY }

            onVisibleChanged: {
                if (visible) {
                    edEnterAnim.restart();
                }
            }

            ParallelAnimation {
                id: edEnterAnim
                NumberAnimation {
                    target: inlineEditorBox; property: "opacity"
                    from: 0.0; to: 1.0
                    duration: Theme.animInlineSwap; easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: inlineEditorBox; property: "animY"
                    from: Theme.motionEnabled ? -4 : 0; to: 0
                    duration: Theme.animInlineSwap; easing.type: Easing.OutCubic
                }
            }

            Column {
                id: edCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 8
                spacing: 6

                // Hero single-stroke capture box
                Rectangle {
                    width: parent.width
                    height: 34
                    radius: Theme.bentoRowRadius
                    color: Theme.railModuleBg
                    border.width: Theme.borderWidth
                    border.color: root.conflictAction.length > 0
                        ? Theme.dangerBorder
                        : (SettingsService.recordingKeybind ? Theme.accent : Theme.borderFrosted)

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.startCapturing()
                    }

                    // Live modifier preview while holding modifiers in capture mode
                    Row {
                        visible: SettingsService.recordingKeybind && root.heldModifiers.length > 0
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.right: clearDraftBtn.left
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Repeater {
                            model: root.heldModifiers

                            delegate: Rectangle {
                                required property string modelData
                                height: 22
                                implicitWidth: heldTxt.implicitWidth + 10
                                radius: 5
                                color: Theme.accentSubtle
                                border.width: Theme.borderWidth
                                border.color: Theme.accentBorder

                                UiText {
                                    id: heldTxt
                                    anchors.centerIn: parent
                                    role: "micro"
                                    font.weight: Font.DemiBold
                                    text: modelData
                                    color: Theme.accent
                                }
                            }
                        }

                        UiText {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "micro"
                            font.weight: Font.DemiBold
                            text: "+ ..."
                            color: Theme.textMuted
                        }
                    }

                    // Listening prompt when capturing with no modifier held yet
                    UiText {
                        visible: SettingsService.recordingKeybind && root.heldModifiers.length === 0
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.right: clearDraftBtn.left
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        role: "caption"
                        font.weight: Font.Medium
                        text: Strings.settingsKbRecordPrompt
                        color: Theme.textPrimary
                        elide: Text.ElideRight
                    }

                    // Captured keycaps when not actively listening
                    Row {
                        visible: !SettingsService.recordingKeybind
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.right: clearDraftBtn.left
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        clip: true

                        Repeater {
                            model: root.draftParts

                            delegate: Rectangle {
                                required property string modelData
                                height: 22
                                implicitWidth: capTxt.implicitWidth + 10
                                radius: 5
                                color: Theme.surfaceSecondary
                                border.width: Theme.borderWidth
                                border.color: Theme.borderFrosted

                                UiText {
                                    id: capTxt
                                    anchors.centerIn: parent
                                    role: "micro"
                                    font.weight: Font.DemiBold
                                    text: modelData
                                    color: Theme.textPrimary
                                }
                            }
                        }

                        UiText {
                            visible: root.draftParts.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            role: "micro"
                            text: Strings.settingsKbRecordPrompt
                            color: Theme.textMuted
                        }
                    }

                    // Discrete Clear button
                    Rectangle {
                        id: clearDraftBtn
                        visible: root.draftParts.length > 0 && !SettingsService.recordingKeybind
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        height: 22
                        implicitWidth: clearTxt.implicitWidth + 10
                        radius: 5
                        color: "transparent"

                        StateOverlay {
                            hovered: clearMouse.containsMouse
                            pressed: clearMouse.pressed
                        }

                        UiText {
                            id: clearTxt
                            anchors.centerIn: parent
                            role: "micro"
                            text: Strings.settingsKbClearBtn
                            color: clearMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                        }

                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.clearDraftCombo()
                        }
                    }
                }

                // Inline conflict alert (strictly blocks saving)
                Rectangle {
                    id: conflictBanner
                    readonly property bool shown: root.conflictAction.length > 0
                    visible: shown
                    width: parent.width
                    implicitHeight: confRow.implicitHeight + 10
                    radius: Theme.bentoRowRadius
                    color: Theme.dangerSubtle
                    border.width: Theme.borderWidth
                    border.color: Theme.dangerBorder

                    property real animY: 0
                    transform: Translate { y: conflictBanner.animY }

                    onVisibleChanged: {
                        if (visible) {
                            confEnterAnim.restart();
                        }
                    }

                    ParallelAnimation {
                        id: confEnterAnim
                        NumberAnimation {
                            target: conflictBanner; property: "opacity"
                            from: 0.0; to: 1.0
                            duration: Theme.animInlineSwap; easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: conflictBanner; property: "animY"
                            from: Theme.motionEnabled ? -4 : 0; to: 0
                            duration: Theme.animInlineSwap; easing.type: Easing.OutCubic
                        }
                    }

                    Row {
                        id: confRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: 6
                        spacing: 6

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "alert-triangle"
                            size: 14
                            color: Theme.danger
                        }

                        UiText {
                            width: parent.width - 20
                            role: "micro"
                            text: Strings.settingsKbConflictInlinePrefix + " " + root.conflictAction + ". " + Strings.settingsKbConflictInlineSuffix
                            color: Theme.danger
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                // Action / command input (focusing pauses capture and releases Umbriel inhibition)
                TextField {
                    id: titleField
                    width: parent.width
                    fieldHeight: 30
                    fontSize: Theme.fontSizeSm
                    placeholder: Strings.settingsKbTitlePlaceholder
                    text: root.draftTitle
                    onTextChanged: root.draftTitle = text
                    onEscaped: root.closeEditor()
                }

                Connections {
                    target: titleField.inputItem
                    function onActiveFocusChanged() {
                        if (titleField.inputItem.activeFocus) {
                            root.stopCapturing();
                        }
                    }
                }

                TextField {
                    id: actionField
                    width: parent.width
                    fieldHeight: 30
                    fontSize: Theme.fontSizeSm
                    placeholder: Strings.settingsKbActionPlaceholder
                    text: root.draftAction
                    onTextChanged: root.draftAction = text
                    onEscaped: root.closeEditor()
                }

                Connections {
                    target: actionField.inputItem
                    function onActiveFocusChanged() {
                        if (actionField.inputItem.activeFocus) {
                            root.stopCapturing();
                        }
                    }
                }

                // Footer actions
                Item {
                    width: parent.width
                    height: 26

                    ActionButton {
                        visible: root.editingOldCombo.length > 0
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        size: "small"
                        text: root.confirmDelete ? Strings.sessionConfirm : Strings.settingsKbDeleteBtn
                        onClicked: {
                            if (root.confirmDelete) {
                                SettingsService.removeKeybind(root.editingOldCombo);
                                root.closeEditor();
                            } else {
                                root.confirmDelete = true;
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        ActionButton {
                            size: "small"
                            text: Strings.sessionCancel
                            onClicked: root.closeEditor()
                        }

                        ActionButton {
                            size: "small"
                            variant: "primary"
                            text: Strings.settingsKbSaveBtn
                            enabled: root.canSave
                            onClicked: {
                                if (!root.canSave) {
                                    return;
                                }
                                root.stopCapturing();
                                SettingsService.upsertKeybind(root.editingOldCombo, root.draftCombo, root.draftAction, root.draftTitle);
                            }
                        }
                    }
                }
            }
        }

        // Keybinds scrollable list
        ListView {
            id: kbListView
            width: parent.width
            height: Math.min(contentHeight, 210)
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: root.filteredKeybinds

            readonly property bool scrollable: contentHeight > height + 2

            ScrollBar.vertical: ScrollBar {
                policy: kbListView.scrollable ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
                width: 6
                background: Item {}
                contentItem: Rectangle {
                    implicitWidth: 4
                    radius: 2
                    color: Theme.textMuted
                    opacity: 0.42
                }
            }

            delegate: Rectangle {
                id: kbRow
                required property var modelData
                required property int index

                function friendlyTitle(act) {
                    const a = (act || "").trim();
                    const low = a.toLowerCase();
                    if (low === "spawn kitty" || low === "spawn foot") return "Abrir terminal";
                    if (low.indexOf("call launcher") !== -1) return "Abrir lanzador";
                    if (low.indexOf("call files") !== -1) return "Abrir archivos";
                    if (low.indexOf("call capture") !== -1) return "Capturar pantalla";
                    if (low.indexOf("call recorder") !== -1) return "Grabar pantalla";
                    if (low.indexOf("call lock") !== -1) return Strings.tr("Lock session", "Bloquear sesión");
                    if (low.indexOf("call shell reload") !== -1) return Strings.tr("Reload shell & Umbriel", "Recargar shell y Umbriel");
                    if (low.indexOf("call audio up") !== -1) return "Subir volumen";
                    if (low.indexOf("call audio down") !== -1) return "Bajar volumen";
                    if (low.indexOf("call audio mute") !== -1) return "Silenciar audio";
                    if (low.indexOf("call switcher next") !== -1) return "Siguiente ventana";
                    if (low.indexOf("call switcher prev") !== -1) return "Ventana anterior";
                    if (low === "window-close") return "Cerrar ventana";
                    if (low === "window-minimize") return "Minimizar ventana";
                    if (low === "window-toggle-maximize") return "Maximizar ventana";
                    if (low === "window-toggle-maximize-to-edges") return "Maximizar sin márgenes";
                    if (low === "window-center") return "Centrar ventana";
                    if (low === "window-toggle-pinned") return "Fijar ventana";
                    if (low === "window-toggle-fullscreen") return "Pantalla completa";
                    if (low === "window-toggle-windowed-fullscreen") return "Pantalla completa en ventana";
                    if (low === "workspace-toggle-show-desktop") return "Mostrar escritorio";
                    if (low === "workspace-previous") return "Espacio anterior";
                    if (low === "workspace-next") return "Espacio siguiente";
                    if (low === "overview-toggle") return "Vista general";
                    if (low === "session-quit") return "Cerrar sesión";
                    if (low === "zoom-in") return "Acercar pantalla";
                    if (low === "zoom-out") return "Alejar pantalla";
                    if (low.indexOf("workspace-switch --index ") === 0) return "Ir al espacio " + a.slice(25);
                    if (low.indexOf("window-move-to-workspace --index ") === 0) return "Mover al espacio " + a.slice(33);
                    if (low.indexOf("scratchpad") !== -1) return "Panel rápido (scratchpad)";
                    if (low.indexOf("spawn ") === 0) return "Ejecutar " + a.slice(6).split(" ")[0];
                    return a;
                }

                function shortCommand(act) {
                    const a = (act || "").trim();
                    return a.replace(/qs ipc -p \S+ call /g, "ipc ");
                }

                function formattedCombo(combo) {
                    return (combo || "").split("+").map(function(part) {
                        const p = part.trim();
                        return p === "Mod" ? "Super" : p;
                    }).join(" + ");
                }

                width: kbListView.width - (kbListView.scrollable ? 8 : 0)
                height: 38
                radius: Theme.bentoRowRadius
                color: "transparent"

                Rectangle {
                    visible: kbRow.index > 0
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: 6
                    anchors.rightMargin: 6
                    height: 1
                    color: Theme.borderHairline
                }

                StateOverlay {
                    hovered: kbRowMouse.containsMouse
                }

                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 6
                    anchors.right: kbRightRow.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    UiText {
                        width: parent.width
                        role: "caption"
                        font.weight: Font.Medium
                        text: (kbRow.modelData && kbRow.modelData.title && kbRow.modelData.title.length > 0)
                            ? kbRow.modelData.title
                            : kbRow.friendlyTitle(kbRow.modelData.action)
                        color: Theme.textPrimary
                        elide: Text.ElideRight
                    }

                    UiText {
                        width: parent.width
                        role: "micro"
                        mono: true
                        text: kbRow.shortCommand(kbRow.modelData.action)
                        color: Theme.textMuted
                        elide: Text.ElideRight
                    }
                }

                Row {
                    id: kbRightRow
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    // Single unified flat monospace shortcut chip (no 4-box border soup)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 22
                        implicitWidth: comboChipTxt.implicitWidth + 14
                        radius: 6
                        color: Theme.surfaceTrack

                        UiText {
                            id: comboChipTxt
                            anchors.centerIn: parent
                            role: "micro"
                            mono: true
                            font.weight: Font.Medium
                            text: kbRow.formattedCombo(kbRow.modelData.combo)
                            color: Theme.textPrimary
                        }
                    }

                    // Clean ghost Edit action (no outline)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 22
                        implicitWidth: edBtnTxt.implicitWidth + 10
                        radius: 5
                        color: "transparent"

                        StateOverlay {
                            hovered: edBtnMouse.containsMouse
                            pressed: edBtnMouse.pressed
                        }

                        UiText {
                            id: edBtnTxt
                            anchors.centerIn: parent
                            role: "micro"
                            font.weight: Font.Medium
                            text: Strings.settingsKbEditBtn
                            color: edBtnMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                        }

                        MouseArea {
                            id: edBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openEditor(kbRow.modelData.combo, kbRow.modelData.action, kbRow.modelData.title || "")
                        }
                    }
                }

                MouseArea {
                    id: kbRowMouse
                    anchors.fill: parent
                    z: -1
                    hoverEnabled: true
                }
            }
        }
    }

    // ========================================================================
    // Card 2: Autostart ([general].autostart)
    // ========================================================================
    BentoCard {
        objectName: "kb-autostart"
        pad: 10
        spacing: Theme.space2

        Item {
            width: parent.width
            height: 26

            UiText {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                role: "micro"
                font.weight: Font.DemiBold
                text: Strings.settingsSectionAutostart.toUpperCase()
                color: Theme.textMuted
            }

            ActionButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                size: "small"
                text: "+ " + Strings.settingsAutostartAddBtn
                onClicked: root.showAddAutostart = !root.showAddAutostart
            }
        }

        // Inline add autostart form
        Row {
            visible: root.showAddAutostart
            width: parent.width
            spacing: 6

            TextField {
                id: newAutoField
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - addAutoBtn.implicitWidth - 6
                fieldHeight: 26
                fontSize: Theme.fontSizeSm
                placeholder: Strings.settingsAutostartPlaceholder
                onAccepted: {
                    root.addAutostartCmd(text);
                    text = "";
                }
            }

            ActionButton {
                id: addAutoBtn
                anchors.verticalCenter: parent.verticalCenter
                size: "small"
                variant: "primary"
                text: Strings.settingsKbSaveBtn
                enabled: newAutoField.text.trim().length > 0
                onClicked: {
                    root.addAutostartCmd(newAutoField.text);
                    newAutoField.text = "";
                }
            }
        }

        Repeater {
            model: SettingsService.autostartList

            delegate: Item {
                id: autoRow
                required property var modelData
                required property int index
                readonly property bool isEditing: root.editingAutostartIndex === index
                width: parent.width
                height: 30

                // Inline command editor
                Row {
                    visible: autoRow.isEditing
                    anchors.fill: parent
                    spacing: 6

                    TextField {
                        id: editAutoField
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 56
                        fieldHeight: 26
                        fontSize: Theme.fontSizeSm
                        placeholder: Strings.settingsAutostartPlaceholder
                        onVisibleChanged: {
                            if (visible) {
                                text = autoRow.modelData.cmd || "";
                                forceActiveFocus();
                            }
                        }
                        onAccepted: root.editAutostartAt(autoRow.index, text)
                        Keys.onEscapePressed: root.editingAutostartIndex = -1
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22
                        height: 22
                        radius: 5
                        color: saveAutoMouse.containsMouse ? Theme.accentSubtle : Theme.surfaceSecondary
                        border.width: Theme.borderWidth
                        border.color: saveAutoMouse.containsMouse ? Theme.accentBorder : Theme.borderHairline

                        Icon {
                            anchors.centerIn: parent
                            name: "check"
                            size: 13
                            color: editAutoField.text.trim().length > 0 ? Theme.accent : Theme.textMuted
                        }

                        MouseArea {
                            id: saveAutoMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: editAutoField.text.trim().length > 0
                            onClicked: root.editAutostartAt(autoRow.index, editAutoField.text)
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22
                        height: 22
                        radius: 5
                        color: cancelAutoMouse.containsMouse ? Theme.surfaceHover : "transparent"

                        Icon {
                            anchors.centerIn: parent
                            name: "x"
                            size: 13
                            color: cancelAutoMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                        }

                        MouseArea {
                            id: cancelAutoMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.editingAutostartIndex = -1
                        }
                    }
                }

                // Read-only row with inline edit trigger
                UiText {
                    visible: !autoRow.isEditing
                    anchors.left: parent.left
                    anchors.right: autoCtrls.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    role: "caption"
                    mono: true
                    text: modelData.cmd
                    color: modelData.enabled ? Theme.textPrimary : Theme.textMuted
                    elide: Text.ElideRight

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onDoubleClicked: root.editingAutostartIndex = autoRow.index
                    }
                }

                Row {
                    id: autoCtrls
                    visible: !autoRow.isEditing
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    CeramicSwitch {
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Boolean(modelData.enabled)
                        onToggled: function(nextVal) {
                            root.toggleAutostartAt(index, nextVal);
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22
                        height: 22
                        radius: 5
                        color: editAutoMouse.containsMouse ? Theme.surfaceHover : "transparent"

                        Icon {
                            anchors.centerIn: parent
                            name: "pencil"
                            size: 13
                            color: editAutoMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                        }

                        MouseArea {
                            id: editAutoMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.editingAutostartIndex = autoRow.index
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22
                        height: 22
                        radius: 5
                        color: delAutoMouse.containsMouse ? Theme.dangerSubtle : "transparent"

                        Icon {
                            anchors.centerIn: parent
                            name: "trash-2"
                            size: 14
                            color: delAutoMouse.containsMouse ? Theme.danger : Theme.textMuted
                        }

                        MouseArea {
                            id: delAutoMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.removeAutostartAt(index)
                        }
                    }
                }
            }
        }
    }
}
