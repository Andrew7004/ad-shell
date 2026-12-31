import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../theme"
import "../../i18n"
import "../../services"
import "../ui"

Loader {
    id: weatherPopoverLoader
    readonly property bool isOpen: ControlCenterService.activePopover === "weather"
    property bool closing: false

    // Keep the window once it has been opened: mapping a fresh layer surface on every open
    // stalls the first frames by ~120 ms. While closed it stays mapped but empty, with no
    // input region and no keyboard focus.
    property bool warmed: false
    // A screen change can destroy the kept window: drop it while closed, so the next open builds a new one
    Connections {
        target: ControlCenterService
        function onScreensEpochChanged() {
            if (!(isOpen || closing)) {
                warmed = false;
            }
        }
    }
    active: isOpen || closing || warmed
    onLoaded: {
        warmed = true;
        _syncShown();
    }
    onClosingChanged: _syncShown()
    // Keyboard focus is taken once the enter animation has run: the focus switch makes the
    // compositor hold the next frame (~60 ms), which showed as a hitch mid-animation
    property bool focusReady: false
    Timer {
        id: focusDelay
        interval: Theme.animPopoverIn + 40
        onTriggered: weatherPopoverLoader.focusReady = weatherPopoverLoader.isOpen
    }
    function _syncShown() {
        if (!item || !item.contentItem) {
            return;
        }
        const shown = isOpen || closing;
        item.contentItem.visible = shown;
        if (isOpen) {
            if (!focusReady) {
                focusDelay.restart();
            }
        } else {
            focusDelay.stop();
            focusReady = false;
        }
        if (!shown && item.clearOnHide) {
            item.clearOnHide();
        }
    }
    sourceComponent: weatherPopoverComponent

    onIsOpenChanged: {
        if (isOpen) {
            _syncShown();
        }
        if (isOpen) {
            closing = false;
            if (item && item.playEnter) {
                item.playEnter();
            }
        } else if (ControlCenterService.activePopover.length > 0) {
            closing = false;
        } else if (item && item.playExit) {
            closing = true;
            item.playExit();
        }
        _syncShown();
    }

    Component {
        id: weatherPopoverComponent

        // Fixed-Weather anchor with click-through mask: Region { item: bentoContainer }.
        // Transparent right side passes clicks through to underlying windows when calendar is collapsed.
        PanelWindow {
            id: overlayWindow
            screen: ControlCenterService.popoverScreen

            property bool calendarOpen: false
            property int viewYear: new Date().getFullYear()
            property int viewMonth: new Date().getMonth()

            readonly property date todayDate: new Date()
            readonly property bool isCurrentMonth: (
                viewYear === todayDate.getFullYear() &&
                viewMonth === todayDate.getMonth()
            )

            readonly property var calendarCells: {
                const y = viewYear;
                const m = viewMonth;
                const firstDow = (new Date(y, m, 1).getDay() + 6) % 7; // Monday = 0
                const daysInMonth = new Date(y, m + 1, 0).getDate();
                const prevDays = new Date(y, m, 0).getDate();
                const tY = todayDate.getFullYear();
                const tM = todayDate.getMonth();
                const tD = todayDate.getDate();

                const cells = [];
                for (let i = firstDow - 1; i >= 0; --i) {
                    cells.push({ day: prevDays - i, muted: true, today: false });
                }
                for (let d = 1; d <= daysInMonth; ++d) {
                    cells.push({
                        day: d,
                        muted: false,
                        today: (y === tY && m === tM && d === tD)
                    });
                }
                let nextDay = 1;
                while (cells.length < 42) {
                    cells.push({ day: nextDay, muted: true, today: false });
                    nextDay += 1;
                }
                return cells;
            }

            property int calSlideDir: 1

            function _triggerCalSlide(dir) {
                calSlideDir = dir;
                calGridSlideAnim.stop();
                calGridSlideAnim.restart();
            }

            function prevMonth() {
                if (viewMonth === 0) {
                    viewMonth = 11;
                    viewYear -= 1;
                } else {
                    viewMonth -= 1;
                }
                _triggerCalSlide(-1);
            }

            function nextMonth() {
                if (viewMonth === 11) {
                    viewMonth = 0;
                    viewYear += 1;
                } else {
                    viewMonth += 1;
                }
                _triggerCalSlide(1);
            }

            function goToday() {
                const now = new Date();
                const targetVal = now.getFullYear() * 12 + now.getMonth();
                const curVal = viewYear * 12 + viewMonth;
                viewYear = now.getFullYear();
                viewMonth = now.getMonth();
                if (targetVal !== curVal) {
                    _triggerCalSlide(targetVal > curVal ? 1 : -1);
                }
            }

            function toggleCalendar() {
                calendarOpen = !calendarOpen;
                if (calendarOpen) {
                    calExitAnim.stop();
                    calEnterAnim.restart();
                } else {
                    calEnterAnim.stop();
                    calExitAnim.restart();
                }
            }

            function playEnter() {
                calendarOpen = false;
                calEnterAnim.stop();
                calExitAnim.stop();
                calendarMask.width = 0;
                calendarCard.opacity = 0;
                exitAnim.stop();
                weatherCol.opacity = Theme.motionEnabled ? 0.0 : 1.0;
                bentoContainer.contentAnimY = Theme.motionEnabled ? -4 : 0;
                enterGate.arm();
                keyHandler.forceActiveFocus();
            }

            EnterGate {
                id: enterGate
                onReady: enterAnim.restart()
            }

            function playExit() {
                enterGate.stop();
                enterAnim.stop();
                exitAnim.restart();
            }

            anchors {
                top: true
                left: true
                right: true
            }

            margins {
                top: Theme.popoverTopOffset - 8
            }

            implicitHeight: Math.max(1, bentoContainer.height + 16)
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            mask: Region {
                item: (weatherPopoverLoader.isOpen || weatherPopoverLoader.closing) ? bentoContainer : null
            }

            WlrLayershell.namespace: "kj-popover"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: weatherPopoverLoader.focusReady
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None

            Component.onCompleted: playEnter()

            Item {
                id: keyHandler
                focus: true
                Keys.onEscapePressed: ControlCenterService.hide()
            }

            // Single elevated ceramic Bento container: centers Weather (284px) when collapsed,
            // and smoothly recenters the full diptych (538px) when the calendar drawer expands.
            SurfaceCard {
                id: bentoContainer
                bento: true
                x: Math.round((parent.width - width) / 2)
                y: 8
                width: 284 + Math.round(calendarMask.width)
                height: weatherCol.implicitHeight + (Theme.bentoPadding * 2)

                property real animY: Theme.motionEnabled ? -8 : 0
                property real contentAnimY: Theme.motionEnabled ? -4 : 0
                transform: Translate { y: bentoContainer.animY }
                opacity: Theme.motionEnabled ? Theme.animBlurOpacityFloor : 1.0

                // Uniform Two-Phase Peel: no clip wrapper (intact 16px corners), no scale (zero NativeRendering jitter)
                ParallelAnimation {
                    id: enterAnim
                    NumberAnimation {
                        target: bentoContainer; property: "animY"
                        from: Theme.motionEnabled ? -8 : 0; to: 0
                        duration: Theme.animPopoverIn
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: bentoContainer; property: "opacity"
                        from: Theme.motionEnabled ? Theme.animBlurOpacityFloor : 1.0; to: 1.0
                        duration: Theme.animOpacityIn
                        easing.type: Easing.OutCubic
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: Theme.motionLevel === "spring" ? 25 : 0 }
                        ParallelAnimation {
                            NumberAnimation {
                                target: weatherCol; property: "opacity"
                                from: Theme.motionEnabled ? 0.0 : 1.0; to: 1.0
                                duration: Theme.motionEnabled ? Math.round(130 * Theme.motionScale) : 0
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                target: bentoContainer; property: "contentAnimY"
                                from: Theme.motionEnabled ? -4 : 0; to: 0
                                duration: Theme.motionEnabled ? Math.round(140 * Theme.motionScale) : 0
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                ParallelAnimation {
                    id: exitAnim
                    onFinished: {
                        overlayWindow.calendarOpen = false;
                        weatherPopoverLoader.closing = false;
                    }
                    NumberAnimation {
                        target: weatherCol; property: "opacity"
                        to: 0.0; duration: Theme.motionEnabled ? Math.round(65 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: calendarCard; property: "opacity"
                        to: 0.0; duration: Theme.motionEnabled ? Math.round(65 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: bentoContainer; property: "contentAnimY"
                        to: -4; duration: Theme.motionEnabled ? Math.round(65 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: bentoContainer; property: "animY"
                        to: -6; duration: Theme.motionEnabled ? Math.round(105 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: bentoContainer; property: "opacity"
                        to: 0.0; duration: Theme.motionEnabled ? Math.round(105 * Theme.motionScale) : 0
                        easing.type: Easing.InCubic
                    }
                }

                // ============================================================
                // LEFT COLUMN: Weather (272px inner / 284px with padding)
                // ============================================================
                Column {
                    id: weatherCol
                    opacity: Theme.motionEnabled ? 0.0 : 1.0
                    transform: Translate { y: bentoContainer.contentAnimY }
                    x: Theme.bentoPadding
                    y: Theme.bentoPadding
                    width: 272
                    spacing: Theme.bentoSpacing

                    // Card 1: Weather Hero
                    BentoCard {
                        id: heroCard
                        spacing: 6
                        hoverTracking: true

                        Item {
                            width: parent.width
                            height: 30

                            Column {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1

                                UiText {
                                    role: "title"
                                    text: WeatherService.city
                                    color: Theme.textPrimary
                                }

                                UiText {
                                    role: "caption"
                                    text: WeatherService.isLoading && !WeatherService.hasData
                                        ? Strings.weatherLoading
                                        : (WeatherService.offline && !WeatherService.hasData
                                            ? Strings.weatherOffline
                                            : WeatherService.conditionLabel)
                                    color: Theme.textSecondary
                                }
                            }

                            Rectangle {
                                anchors.right: parent.right
                                anchors.top: parent.top
                                width: 22
                                height: 22
                                radius: Theme.bentoRowRadius
                                color: "transparent"

                                StateOverlay {
                                    hovered: refreshMouse.containsMouse
                                    pressed: refreshMouse.pressed
                                }

                                Icon {
                                    id: weatherRefreshIcon
                                    anchors.centerIn: parent
                                    name: "refresh-cw"
                                    size: 14
                                    color: (WeatherService.isLoading || refreshMouse.containsMouse) ? Theme.accent : Theme.textSecondary

                                    RotationAnimation on rotation {
                                        from: 0
                                        to: 360
                                        duration: 900
                                        loops: Animation.Infinite
                                        running: WeatherService.isLoading && Theme.motionEnabled
                                        onRunningChanged: {
                                            if (!running) {
                                                weatherRefreshIcon.rotation = 0;
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: refreshMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !WeatherService.isLoading
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: WeatherService.refresh()
                                }
                            }
                        }

                        // Main temperature + animated bicolor weather icon (40px Hero)
                        Item {
                            width: parent.width
                            height: 42

                            Row {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 12

                                WeatherIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    condition: WeatherService.conditionKey
                                    iconSize: 40
                                    subtle: false
                                    backdropColor: Theme.railModuleBg
                                    animated: weatherPopoverLoader.isOpen && Theme.motionLevel !== "off"
                                }

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "display"
                                    tabular: true
                                    font.pointSize: 28 * 0.75
                                    text: WeatherService.hasData ? (WeatherService.displayTemperature + "°") : "--°"
                                    color: Theme.textPrimary
                                }
                            }

                            UiText {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                role: "caption"
                                tabular: true
                                text: Strings.formatShortDate(overlayWindow.todayDate)
                                color: Theme.textMuted
                            }
                        }

                        // Metadata bar: Feels like, humidity, wind
                        Rectangle {
                            width: parent.width
                            height: Theme.borderWidth
                            color: Theme.borderSubtle
                        }

                        Item {
                            width: parent.width
                            height: 16

                            Row {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "thermometer"
                                    size: 12
                                    color: Theme.accent
                                }

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "caption"
                                    tabular: true
                                    text: Strings.weatherFeelsLike + " " + (WeatherService.hasData ? (WeatherService.displayApparentTemperature + "°") : "--°")
                                    color: Theme.textMuted
                                }
                            }

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "droplets"
                                    size: 12
                                    color: Theme.accent
                                }

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "caption"
                                    tabular: true
                                    text: WeatherService.hasData ? (WeatherService.humidity + "%") : "--%"
                                    color: Theme.textMuted
                                }
                            }

                            Row {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "wind"
                                    size: 12
                                    color: Theme.accent
                                }

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "caption"
                                    tabular: true
                                    text: WeatherService.hasData ? (WeatherService.windSpeed + " km/h") : "-- km/h"
                                    color: Theme.textMuted
                                }
                            }
                        }
                    }

                    // Card 2: 4-slot Forecast
                    BentoCard {
                        spacing: 6

                        UiText {
                            leftPadding: 2
                            role: "micro"
                            text: Strings.weatherForecastTitle
                            color: Theme.textMuted
                        }

                        Row {
                            width: parent.width
                            spacing: Theme.space1

                            readonly property real slotWidth: (width - (Theme.space1 * 3)) / 4

                            Repeater {
                                model: WeatherService.forecastSlots.length > 0
                                    ? WeatherService.forecastSlots
                                    : [
                                        { time: "--:--", condition: "cloudy", temp: "--" },
                                        { time: "--:--", condition: "cloudy", temp: "--" },
                                        { time: "--:--", condition: "cloudy", temp: "--" },
                                        { time: "--:--", condition: "cloudy", temp: "--" }
                                    ]

                                delegate: Rectangle {
                                    required property var modelData

                                    width: parent.slotWidth
                                    height: 62
                                    radius: Theme.bentoRowRadius
                                    color: "transparent"

                                    StateOverlay {
                                        hovered: colHover.hovered
                                    }

                                    HoverHandler {
                                        id: colHover
                                    }

                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        UiText {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            role: "micro"
                                            tabular: true
                                            text: modelData.time
                                            color: Theme.textMuted
                                        }

                                        WeatherIcon {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            condition: modelData.condition || "cloudy"
                                            iconSize: 16
                                            subtle: true
                                            backdropColor: colHover.hovered ? Theme.surfaceHover : Theme.railModuleBg
                                            animated: colHover.hovered
                                        }

                                        UiText {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            role: "body"
                                            tabular: true
                                            font.weight: Font.DemiBold
                                            text: String(WeatherService.formatTemp(modelData.temp)) + "°"
                                            color: Theme.textPrimary
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Card 3: Lateral Calendar Trigger (32px, rotating chevron-right)
                    BentoCard {
                        padV: 4
                        padH: 6

                        Rectangle {
                            width: parent.width
                            height: 32
                            radius: Theme.bentoRowRadius
                            color: "transparent"

                            StateOverlay {
                                hovered: calTrigMouse.containsMouse
                                pressed: calTrigMouse.pressed
                            }

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 7

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "calendar"
                                    size: 14
                                    color: (overlayWindow.calendarOpen || calTrigMouse.containsMouse) ? Theme.accent : Theme.textSecondary
                                }

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "body"
                                    text: Strings.formatShortDate(overlayWindow.todayDate)
                                    color: Theme.textPrimary
                                }
                            }

                            Icon {
                                anchors.right: parent.right
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                name: "chevron-right"
                                size: 14
                                color: overlayWindow.calendarOpen ? Theme.textPrimary : Theme.textMuted
                                rotation: overlayWindow.calendarOpen ? 180 : 0

                                Behavior on rotation {
                                    NumberAnimation {
                                        duration: Theme.motionEnabled ? Math.round(200 * Theme.motionScale) : 0
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            MouseArea {
                                id: calTrigMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: overlayWindow.toggleCalendar()
                            }
                        }
                    }
                }

                // ============================================================
                // RIGHT COLUMN: Monthly Calendar (248px fixed)
                // ============================================================
                Item {
                    id: calendarMask
                    x: Theme.bentoPadding + weatherCol.width
                    y: Theme.bentoPadding
                    width: 0
                    height: weatherCol.implicitHeight
                    clip: true

                    ParallelAnimation {
                        id: calEnterAnim
                        NumberAnimation {
                            target: calendarMask; property: "width"
                            to: 248 + Theme.bentoSpacing; duration: Theme.animDrawerIn
                            easing.type: Easing.OutBack; easing.overshoot: Theme.animDrawerOvershoot
                        }
                        NumberAnimation {
                            target: calTrans; property: "x"
                            from: -16; to: 0; duration: Theme.animDrawerIn
                            easing.type: Easing.OutBack; easing.overshoot: Theme.animDrawerOvershoot
                        }
                        NumberAnimation {
                            target: calendarCard; property: "opacity"
                            from: Theme.animBlurOpacityFloor; to: 1.0
                            duration: Theme.motionEnabled ? Math.round(190 * Theme.motionScale) : 0
                            easing.type: Easing.OutCubic
                        }
                    }

                    ParallelAnimation {
                        id: calExitAnim
                        NumberAnimation {
                            target: calendarMask; property: "width"
                            to: 0; duration: Theme.animDrawerOut; easing.type: Easing.InCubic
                        }
                        NumberAnimation {
                            target: calTrans; property: "x"
                            to: -12; duration: Theme.animDrawerOut; easing.type: Easing.InCubic
                        }
                        NumberAnimation {
                            target: calendarCard; property: "opacity"
                            to: 0.0; duration: Theme.animDrawerOut; easing.type: Easing.InCubic
                        }
                    }

                    Rectangle {
                        id: calendarCard
                        x: Theme.bentoSpacing
                        y: 0
                        width: 248
                        height: weatherCol.implicitHeight
                        radius: Theme.bentoCardRadius
                        color: Theme.railModuleBg
                        border.width: Theme.borderWidth
                        border.color: Theme.railModuleBorder
                        opacity: 0

                        transform: Translate {
                            id: calTrans
                            x: -16
                        }

                        Column {
                            anchors.fill: parent
                            anchors.margins: Theme.bentoCardPadding
                            spacing: 6

                            // Month + Year header + Today + Prev/Next arrows
                            Item {
                                width: parent.width
                                height: 24

                                UiText {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "title"
                                    text: Strings.fullMonths[overlayWindow.viewMonth] + " " + overlayWindow.viewYear
                                    color: Theme.textPrimary
                                }

                                Row {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2

                                    Rectangle {
                                        visible: !overlayWindow.isCurrentMonth
                                        anchors.verticalCenter: parent.verticalCenter
                                        height: 20
                                        implicitWidth: todayBtnLabel.implicitWidth + 10
                                        radius: 5
                                        color: Theme.accentSubtle
                                        border.width: Theme.borderWidth
                                        border.color: Theme.accentBorder

                                        StateOverlay {
                                            hovered: todayMouse.containsMouse
                                            pressed: todayMouse.pressed
                                        }

                                        UiText {
                                            id: todayBtnLabel
                                            anchors.centerIn: parent
                                            role: "micro"
                                            font.weight: Font.DemiBold
                                            text: Strings.calendarToday
                                            color: Theme.accent
                                        }

                                        MouseArea {
                                            id: todayMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: overlayWindow.goToday()
                                        }
                                    }

                                    Rectangle {
                                        width: 22
                                        height: 22
                                        radius: Theme.bentoRowRadius
                                        color: "transparent"

                                        StateOverlay {
                                            hovered: prevMouse.containsMouse
                                            pressed: prevMouse.pressed
                                        }

                                        Icon {
                                            anchors.centerIn: parent
                                            name: "chevron-left"
                                            size: 14
                                            color: prevMouse.containsMouse ? Theme.accent : Theme.textSecondary
                                        }

                                        MouseArea {
                                            id: prevMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: overlayWindow.prevMonth()
                                        }
                                    }

                                    Rectangle {
                                        width: 22
                                        height: 22
                                        radius: Theme.bentoRowRadius
                                        color: "transparent"

                                        StateOverlay {
                                            hovered: nextMouse.containsMouse
                                            pressed: nextMouse.pressed
                                        }

                                        Icon {
                                            anchors.centerIn: parent
                                            name: "chevron-right"
                                            size: 14
                                            color: nextMouse.containsMouse ? Theme.accent : Theme.textSecondary
                                        }

                                        MouseArea {
                                            id: nextMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: overlayWindow.nextMonth()
                                        }
                                    }
                                }
                            }

                            // Weekday headers (L M X J V S D)
                            Row {
                                width: parent.width
                                spacing: 2

                                readonly property real cellW: (width - 12) / 7

                                Repeater {
                                    model: Strings.calendarWeekdays

                                    delegate: Item {
                                        required property string modelData
                                        width: parent.cellW
                                        height: 18

                                        UiText {
                                            anchors.centerIn: parent
                                            role: "micro"
                                            text: modelData
                                            color: Theme.textMuted
                                        }
                                    }
                                }
                            }

                            // 6x7 Monthly day grid (clipped fixed-height container with directional micro-slide)
                            Item {
                                width: parent.width
                                height: calDayGrid.implicitHeight
                                clip: true

                                Grid {
                                    id: calDayGrid
                                    width: parent.width
                                    columns: 7
                                    columnSpacing: 2
                                    rowSpacing: 2

                                    property real slideX: 0
                                    transform: Translate { x: calDayGrid.slideX }

                                    readonly property real cellW: (width - 12) / 7

                                    ParallelAnimation {
                                        id: calGridSlideAnim
                                        NumberAnimation {
                                            target: calDayGrid; property: "slideX"
                                            from: overlayWindow.calSlideDir * (Theme.motionLevel === "spring" ? 14 : 0)
                                            to: 0
                                            duration: Theme.animTabSwitch; easing.type: Easing.OutCubic
                                        }
                                        NumberAnimation {
                                            target: calDayGrid; property: "opacity"
                                            from: Theme.motionEnabled ? 0.25 : 1.0
                                            to: 1.0
                                            duration: Theme.animTabSwitch; easing.type: Easing.OutCubic
                                        }
                                    }

                                    Repeater {
                                        model: overlayWindow.calendarCells

                                        delegate: Rectangle {
                                            required property var modelData
                                            width: parent.cellW
                                            height: 26
                                            radius: Theme.bentoRowRadius
                                            color: modelData.today ? Theme.accent : "transparent"

                                            UiText {
                                                anchors.centerIn: parent
                                                role: "caption"
                                                tabular: true
                                                font.weight: modelData.today ? Font.Bold : Font.Medium
                                                text: String(modelData.day)
                                                color: modelData.today
                                                    ? Theme.textOnAccent
                                                    : (modelData.muted ? Theme.textMuted : Theme.textPrimary)
                                                opacity: modelData.muted ? 0.45 : 1.0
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
}
