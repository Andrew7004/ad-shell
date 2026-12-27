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
                    border.color: root.showAllUiFonts ? Theme.borderActive : Theme.railModuleBorder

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
                        border.color: active ? Theme.borderActive : Theme.railModuleBorder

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
                    border.color: root.showAllMonoFonts ? Theme.borderActive : Theme.railModuleBorder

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
                        border.color: active ? Theme.borderActive : Theme.railModuleBorder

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

        // 3. Glyph rendering (NativeRendering | QtRendering)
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
    // Card 2: Specific Font Sizes (Interface, Titles/Bar, Monospace, Display)
    // ========================================================================
    BentoCard {
        objectName: "typo-scale"
        pad: 10
        spacing: Theme.space2

        UiText {
            role: "micro"
            font.weight: Font.DemiBold
            text: Strings.settingsSectionFontSizes.toUpperCase()
            color: Theme.textMuted
        }

        Repeater {
            model: [
                {
                    key: "ui",
                    title: Strings.settingsFontSizeUiLabel,
                    desc: Strings.settingsFontSizeUiDesc,
                    minVal: 9,
                    maxVal: 18,
                    step: 1,
                    value: SettingsService.uiFontSize
                },
                {
                    key: "title",
                    title: Strings.settingsFontSizeTitleLabel,
                    desc: Strings.settingsFontSizeTitleDesc,
                    minVal: 10,
                    maxVal: 20,
                    step: 1,
                    value: SettingsService.titleFontSize
                },
                {
                    key: "mono",
                    title: Strings.settingsFontSizeMonoLabel,
                    desc: Strings.settingsFontSizeMonoDesc,
                    minVal: 9,
                    maxVal: 18,
                    step: 1,
                    value: SettingsService.monoFontSize
                },
                {
                    key: "display",
                    title: Strings.settingsFontSizeDisplayLabel,
                    desc: Strings.settingsFontSizeDisplayDesc,
                    minVal: 28,
                    maxVal: 52,
                    step: 2,
                    value: SettingsService.displayFontSize
                }
            ]

            delegate: SettingsRow {
                id: sizeRow
                required property var modelData
                required property int index

                function applySize(nextPx) {
                    const clamped = Math.max(modelData.minVal, Math.min(modelData.maxVal, nextPx));
                    if (modelData.key === "ui") {
                        SettingsService.setUiFontSize(clamped);
                    } else if (modelData.key === "title") {
                        SettingsService.setTitleFontSize(clamped);
                    } else if (modelData.key === "mono") {
                        SettingsService.setMonoFontSize(clamped);
                    } else if (modelData.key === "display") {
                        SettingsService.setDisplayFontSize(clamped);
                    }
                }

                showDivider: index > 0
                title: modelData.title
                description: modelData.desc

                Row {
                    spacing: 8

                    // Smooth Coral range slider
                    Item {
                        id: szTrack
                        width: 112
                        height: 22
                        anchors.verticalCenter: parent.verticalCenter

                        readonly property real ratio: Math.max(
                            0,
                            Math.min(
                                1,
                                (sizeRow.modelData.value - sizeRow.modelData.minVal)
                                    / Math.max(1, sizeRow.modelData.maxVal - sizeRow.modelData.minVal)
                            )
                        )

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: 4
                            radius: 2
                            color: Theme.surfaceTrack

                            Rectangle {
                                width: Math.round(parent.width * szTrack.ratio)
                                height: parent.height
                                radius: 2
                                color: Theme.accent

                                Behavior on width {
                                    enabled: !szMouse.pressed && Theme.motionEnabled
                                    NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                                }
                            }
                        }

                        Item {
                            width: 10
                            height: 10
                            anchors.verticalCenter: parent.verticalCenter
                            x: Math.max(0, Math.min(parent.width - width, Math.round(parent.width * szTrack.ratio) - 5))

                            Behavior on x {
                                enabled: !szMouse.pressed && Theme.motionEnabled
                                NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 5
                                color: Theme.accent
                                transformOrigin: Item.Center
                                scale: Theme.motionEnabled
                                    ? (szMouse.pressed ? 1.32 : (szMouse.containsMouse ? 1.18 : 1.0))
                                    : 1.0

                                Behavior on scale {
                                    NumberAnimation { duration: Theme.animThumb; easing.type: Easing.OutCubic }
                                }
                            }
                        }

                        MouseArea {
                            id: szMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            preventStealing: true
                            cursorShape: Qt.PointingHandCursor

                            function updateFromX(mx) {
                                const r = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                                const span = sizeRow.modelData.maxVal - sizeRow.modelData.minVal;
                                const step = sizeRow.modelData.step;
                                const raw = sizeRow.modelData.minVal + Math.round((r * span) / step) * step;
                                sizeRow.applySize(raw);
                            }

                            onPressed: function(mouse) { updateFromX(mouse.x); }
                            onPositionChanged: function(mouse) { if (pressed) updateFromX(mouse.x); }
                        }
                    }

                    // Compact Ceramic Coral stepper pill (- | 12 px | +)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 24
                        width: 82
                        radius: Theme.bentoRowRadius
                        color: Theme.surfaceSecondary
                        border.width: Theme.borderWidth
                        border.color: Theme.railModuleBorder

                        Row {
                            anchors.fill: parent
                            spacing: 0

                            Rectangle {
                                width: 22
                                height: parent.height
                                radius: Theme.bentoRowRadius
                                color: "transparent"
                                opacity: sizeRow.modelData.value > sizeRow.modelData.minVal ? 1.0 : 0.35

                                StateOverlay {
                                    hovered: decMouse.containsMouse && decMouse.enabled
                                    pressed: decMouse.pressed && decMouse.enabled
                                }

                                UiText {
                                    anchors.centerIn: parent
                                    role: "body"
                                    font.weight: Font.DemiBold
                                    text: "−"
                                    color: decMouse.containsMouse ? Theme.accent : Theme.textPrimary
                                }

                                MouseArea {
                                    id: decMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: sizeRow.modelData.value > sizeRow.modelData.minVal
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: sizeRow.applySize(sizeRow.modelData.value - sizeRow.modelData.step)
                                }
                            }

                            UiText {
                                width: 38
                                height: parent.height
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                role: "micro"
                                tabular: true
                                font.weight: Font.DemiBold
                                text: sizeRow.modelData.value + " px"
                                color: Theme.textPrimary
                            }

                            Rectangle {
                                width: 22
                                height: parent.height
                                radius: Theme.bentoRowRadius
                                color: "transparent"
                                opacity: sizeRow.modelData.value < sizeRow.modelData.maxVal ? 1.0 : 0.35

                                StateOverlay {
                                    hovered: incMouse.containsMouse && incMouse.enabled
                                    pressed: incMouse.pressed && incMouse.enabled
                                }

                                UiText {
                                    anchors.centerIn: parent
                                    role: "body"
                                    font.weight: Font.DemiBold
                                    text: "+"
                                    color: incMouse.containsMouse ? Theme.accent : Theme.textPrimary
                                }

                                MouseArea {
                                    id: incMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: sizeRow.modelData.value < sizeRow.modelData.maxVal
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: sizeRow.applySize(sizeRow.modelData.value + sizeRow.modelData.step)
                                }
                            }
                        }
                    }
                }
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
                    text: "umbriel config validate -c compositor/config.toml → config: ok"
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
