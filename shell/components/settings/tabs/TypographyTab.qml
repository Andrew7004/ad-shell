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

    property bool showAllUiFonts: false
    property bool showAllMonoFonts: false
    property string uiFontFilter: ""
    property string monoFontFilter: ""

    readonly property var filteredUiFonts: {
        const list = SettingsService.availableUiFonts || [];
        const q = uiFontFilter.trim().toLowerCase();
        if (q.length === 0) {
            return list;
        }
        return list.filter(function(f) { return f.toLowerCase().indexOf(q) !== -1; });
    }

    readonly property var filteredMonoFonts: {
        const list = SettingsService.availableMonoFonts || [];
        const q = monoFontFilter.trim().toLowerCase();
        if (q.length === 0) {
            return list;
        }
        return list.filter(function(f) { return f.toLowerCase().indexOf(q) !== -1; });
    }

    Component.onCompleted: SettingsService.loadFontsIfNeeded()

    // ========================================================================
    // Card 1: Font Families (fc-list), Base Scale & Glyph Rendering
    // ========================================================================
    BentoCard {
        pad: 10
        spacing: Theme.space2

        Item {
            width: parent.width
            height: 16

            UiText {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                role: "micro"
                font.weight: Font.DemiBold
                text: Strings.settingsSectionFonts.toUpperCase()
                color: Theme.textMuted
            }

            UiText {
                visible: SettingsService.fontsLoading
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                role: "micro"
                text: Strings.settingsFontLoading
                color: Theme.textMuted
            }
        }

        // 1. UI Font family
        Column {
            objectName: "typo-ui"
            width: parent.width
            spacing: 6

            Item {
                width: parent.width
                height: 20

                UiText {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    role: "body"
                    text: Strings.settingsUiFontLabel + " · " + SettingsService.uiFont
                    color: Theme.textPrimary
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 20
                    implicitWidth: allUiRow.implicitWidth + 10
                    radius: 5
                    color: root.showAllUiFonts ? Theme.surfaceActive : Theme.surfaceSecondary

                    StateOverlay {
                        hovered: allUiMouse.containsMouse
                        pressed: allUiMouse.pressed
                        activeSurface: root.showAllUiFonts
                    }
                    border.width: Theme.borderWidth
                    border.color: root.showAllUiFonts ? Theme.surfaceActive : Theme.railModuleBorder

                    Row {
                        id: allUiRow
                        anchors.centerIn: parent
                        spacing: 3

                        UiText {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "micro"
                            tabular: true
                            font.weight: Font.DemiBold
                            text: Strings.settingsFontAllToggle + " (" + SettingsService.availableUiFonts.length + ")"
                            color: root.showAllUiFonts ? Theme.textOnActive : Theme.textSecondary
                        }

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "chevron-right"
                            size: 12
                            rotation: root.showAllUiFonts ? 270 : 90
                            color: root.showAllUiFonts ? Theme.textOnActive : Theme.textMuted
                        }
                    }

                    MouseArea {
                        id: allUiMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.showAllUiFonts = !root.showAllUiFonts;
                            if (root.showAllUiFonts) {
                                root.showAllMonoFonts = false;
                            }
                        }
                    }
                }
            }

            // Quick recommended UI font chips
            Flow {
                width: parent.width
                spacing: 4

                Repeater {
                    model: SettingsService.recommendedUiFonts

                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool active: SettingsService.uiFont === modelData
                        height: 24
                        implicitWidth: uiChipTxt.implicitWidth + 14
                        radius: Theme.bentoRowRadius
                        color: active ? Theme.surfaceActive : Theme.surfaceSecondary

                        StateOverlay {
                            hovered: uiChipMouse.containsMouse
                            pressed: uiChipMouse.pressed
                            activeSurface: active
                        }
                        border.width: Theme.borderWidth
                        border.color: active ? Theme.surfaceActive : Theme.railModuleBorder

                        UiText {
                            id: uiChipTxt
                            anchors.centerIn: parent
                            role: "caption"
                            font.weight: active ? Font.DemiBold : Font.Medium
                            text: modelData
                            color: active ? Theme.textOnActive : Theme.textPrimary
                        }

                        MouseArea {
                            id: uiChipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SettingsService.setUiFont(modelData)
                        }
                    }
                }
            }

            // Expandable filterable list of all installed UI fonts
            Rectangle {
                visible: root.showAllUiFonts
                width: parent.width
                height: visible ? (uiPickerCol.implicitHeight + 12) : 0
                radius: Theme.radiusControl
                color: Theme.surfaceSecondary
                border.width: Theme.borderWidth
                border.color: Theme.railModuleBorder

                Column {
                    id: uiPickerCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 6
                    spacing: 6

                    TextField {
                        width: parent.width
                        fieldHeight: 28
                        fontSize: Theme.fontSizeSm
                        placeholder: Strings.settingsFontSearchPlaceholder
                        text: root.uiFontFilter
                        onTextChanged: root.uiFontFilter = text
                    }

                    ListView {
                        id: uiFontList
                        width: parent.width
                        height: Math.min(contentHeight, 132)
                        clip: true
                        spacing: 2
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.filteredUiFonts

                        readonly property bool scrollable: contentHeight > height + 2

                        ScrollBar.vertical: ScrollBar {
                            policy: uiFontList.scrollable ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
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
                            required property string modelData
                            readonly property bool active: SettingsService.uiFont === modelData
                            width: uiFontList.width - (uiFontList.scrollable ? 8 : 0)
                            height: 26
                            radius: Theme.bentoRowRadius
                            color: active ? Theme.surfaceActive : "transparent"

                            StateOverlay {
                                hovered: uiRowMouse.containsMouse
                                pressed: uiRowMouse.pressed
                                activeSurface: active
                            }

                            UiText {
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                role: "caption"
                                font.family: modelData
                                font.weight: active ? Font.DemiBold : Font.Normal
                                text: modelData
                                color: active ? Theme.textOnActive : Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            MouseArea {
                                id: uiRowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SettingsService.setUiFont(modelData);
                                    root.showAllUiFonts = false;
                                }
                            }
                        }
                    }
                }
            }
        }

        // 2. Monospace Font family
        Column {
            objectName: "typo-mono"
            width: parent.width
            spacing: 6

            Rectangle {
                width: parent.width
                height: Theme.borderWidth
                color: Theme.railModuleBorder
            }

            Item {
                width: parent.width
                height: 20

                UiText {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    role: "body"
                    text: Strings.settingsMonoFontLabel + " · " + SettingsService.monoFont
                    color: Theme.textPrimary
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 20
                    implicitWidth: allMonoRow.implicitWidth + 10
                    radius: 5
                    color: root.showAllMonoFonts ? Theme.surfaceActive : Theme.surfaceSecondary

                    StateOverlay {
                        hovered: allMonoMouse.containsMouse
                        pressed: allMonoMouse.pressed
                        activeSurface: root.showAllMonoFonts
                    }
                    border.width: Theme.borderWidth
                    border.color: root.showAllMonoFonts ? Theme.surfaceActive : Theme.railModuleBorder

                    Row {
                        id: allMonoRow
                        anchors.centerIn: parent
                        spacing: 3

                        UiText {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "micro"
                            tabular: true
                            font.weight: Font.DemiBold
                            text: Strings.settingsFontAllToggle + " (" + SettingsService.availableMonoFonts.length + ")"
                            color: root.showAllMonoFonts ? Theme.textOnActive : Theme.textSecondary
                        }

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "chevron-right"
                            size: 12
                            rotation: root.showAllMonoFonts ? 270 : 90
                            color: root.showAllMonoFonts ? Theme.textOnActive : Theme.textMuted
                        }
                    }

                    MouseArea {
                        id: allMonoMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.showAllMonoFonts = !root.showAllMonoFonts;
                            if (root.showAllMonoFonts) {
                                root.showAllUiFonts = false;
                            }
                        }
                    }
                }
            }

            Flow {
                width: parent.width
                spacing: 4

                Repeater {
                    model: SettingsService.recommendedMonoFonts

                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool active: SettingsService.monoFont === modelData
                        height: 24
                        implicitWidth: monoChipTxt.implicitWidth + 14
                        radius: Theme.bentoRowRadius
                        color: active ? Theme.surfaceActive : Theme.surfaceSecondary

                        StateOverlay {
                            hovered: monoChipMouse.containsMouse
                            pressed: monoChipMouse.pressed
                            activeSurface: active
                        }
                        border.width: Theme.borderWidth
                        border.color: active ? Theme.surfaceActive : Theme.railModuleBorder

                        UiText {
                            id: monoChipTxt
                            anchors.centerIn: parent
                            role: "caption"
                            font.weight: active ? Font.DemiBold : Font.Medium
                            text: modelData
                            color: active ? Theme.textOnActive : Theme.textPrimary
                        }

                        MouseArea {
                            id: monoChipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SettingsService.setMonoFont(modelData)
                        }
                    }
                }
            }

            Rectangle {
                visible: root.showAllMonoFonts
                width: parent.width
                height: visible ? (monoPickerCol.implicitHeight + 12) : 0
                radius: Theme.radiusControl
                color: Theme.surfaceSecondary
                border.width: Theme.borderWidth
                border.color: Theme.railModuleBorder

                Column {
                    id: monoPickerCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 6
                    spacing: 6

                    TextField {
                        width: parent.width
                        fieldHeight: 28
                        fontSize: Theme.fontSizeSm
                        placeholder: Strings.settingsFontSearchPlaceholder
                        text: root.monoFontFilter
                        onTextChanged: root.monoFontFilter = text
                    }

                    ListView {
                        id: monoFontList
                        width: parent.width
                        height: Math.min(contentHeight, 132)
                        clip: true
                        spacing: 2
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.filteredMonoFonts

                        readonly property bool scrollable: contentHeight > height + 2

                        ScrollBar.vertical: ScrollBar {
                            policy: monoFontList.scrollable ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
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
                            required property string modelData
                            readonly property bool active: SettingsService.monoFont === modelData
                            width: monoFontList.width - (monoFontList.scrollable ? 8 : 0)
                            height: 26
                            radius: Theme.bentoRowRadius
                            color: active ? Theme.surfaceActive : "transparent"

                            StateOverlay {
                                hovered: monoRowMouse.containsMouse
                                pressed: monoRowMouse.pressed
                                activeSurface: active
                            }

                            UiText {
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                role: "caption"
                                font.family: modelData
                                font.weight: active ? Font.DemiBold : Font.Normal
                                text: modelData
                                color: active ? Theme.textOnActive : Theme.textPrimary
                                elide: Text.ElideRight
                            }

                            MouseArea {
                                id: monoRowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SettingsService.setMonoFont(modelData);
                                    root.showAllMonoFonts = false;
                                }
                            }
                        }
                    }
                }
            }
        }

        // 3. Base scale (90% | 100% | 110%)
        SettingsRow {
            objectName: "typo-scale"
            showDivider: true
            title: Strings.settingsFontScaleLabel

            SegmentedControl {
                model: [
                    { value: 0.9, label: "90%" },
                    { value: 1.0, label: "100%" },
                    { value: 1.1, label: "110%" }
                ]
                currentValue: SettingsService.fontScale
                textRole: "caption"
                tabular: true
                horizontalPad: 7
                onSelected: function(val) { SettingsService.setFontScale(val); }
            }
        }

        // 4. Glyph rendering (NativeRendering | QtRendering)
        SettingsRow {
            objectName: "typo-render"
            showDivider: true
            title: Strings.settingsFontRenderLabel

            SegmentedControl {
                model: [
                    { value: "native", label: Strings.settingsFontRenderNative },
                    { value: "qt", label: Strings.settingsFontRenderQt }
                ]
                currentValue: SettingsService.fontRendering
                textRole: "caption"
                horizontalPad: 7
                onSelected: function(val) { SettingsService.setFontRendering(val); }
            }
        }
    }

    // ========================================================================
    // Card 2: Live Preview + Reset
    // ========================================================================
    BentoCard {
        pad: 10
        spacing: Theme.space2

        UiText {
            role: "micro"
            font.weight: Font.DemiBold
            text: Strings.settingsSectionFontPreview.toUpperCase()
            color: Theme.textMuted
        }

        Rectangle {
            width: parent.width
            implicitHeight: prevCol.implicitHeight + 16
            radius: Theme.radiusControl
            color: Theme.surfaceSecondary
            border.width: Theme.borderWidth
            border.color: Theme.railModuleBorder

            Column {
                id: prevCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 8
                spacing: 6

                // Simulated island line (UI font + Bold app + tnum metrics)
                Item {
                    width: parent.width
                    height: Math.max(uiLeftRow.implicitHeight, uiRightTxt.implicitHeight)

                    Row {
                        id: uiLeftRow
                        anchors.left: parent.left
                        anchors.right: uiRightTxt.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 5

                        UiText {
                            role: "body"
                            font.weight: Font.Bold
                            text: "Firefox"
                            color: Theme.textPrimary
                        }

                        UiText {
                            role: "body"
                            text: Strings.settingsFontPreviewSampleTitle
                            color: Theme.textSecondary
                            elide: Text.ElideRight
                            width: Math.max(40, parent.width - 56)
                        }
                    }

                    UiText {
                        id: uiRightTxt
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        role: "body"
                        tabular: true
                        font.weight: Font.DemiBold
                        text: "01:41 · 24° · 35%"
                        color: Theme.textPrimary
                    }
                }

                // Monospace preview line
                UiText {
                    width: parent.width
                    role: "caption"
                    mono: true
                    text: "umbriel config validate -c umbriel/config.toml → config: ok"
                    color: Theme.textSecondary
                    elide: Text.ElideRight
                }
            }
        }

        // Footer: sync caption + Reset button
        Item {
            width: parent.width
            height: 26

            UiText {
                anchors.left: parent.left
                anchors.right: resetBtn.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                role: "micro"
                text: Strings.settingsFontSyncCaption
                color: Theme.textMuted
                elide: Text.ElideRight
            }

            ActionButton {
                id: resetBtn
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                size: "small"
                text: Strings.settingsReset
                onClicked: SettingsService.resetTypography()
            }
        }
    }
}
