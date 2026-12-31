import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import "../theme"
import "../i18n"
import "../services"
import "ui"

// 3-Island Floating Ceramic TopBar (Left: Workspaces/Windows · Center: Clock/Weather/Bell · Right: Tray/Status/Theme/kj)
PanelWindow {
    id: barWindow

    readonly property string screenName: screen ? screen.name : ""
    readonly property real dpr: (Screen.devicePixelRatio && Screen.devicePixelRatio > 0)
        ? Screen.devicePixelRatio
        : 1.0
    readonly property var workspaceWindows: UmbrielService.workspaceWindowsForOutput(screenName)

    readonly property var trayItems: (SystemTray.items && SystemTray.items.values)
        ? SystemTray.items.values
        : []
    readonly property int trayLimit: SettingsService.trayVisibleLimit
    readonly property var visibleTrayItems: trayItems.slice(0, trayLimit)
    readonly property var overflowTrayItems: trayItems.length > trayLimit ? trayItems.slice(trayLimit) : []

    readonly property bool networkConnected: NetworkService.connectionType === "ethernet" || NetworkService.connectionType === "wifi"
    // One "connections" icon (globe) stands for wired, Wi-Fi and Bluetooth; with no network it is crossed out and dimmed,
    // and its side dot lights up when there is a network or a Bluetooth device connected
    readonly property string networkIconName: networkConnected ? "globe" : "globe-off"
    readonly property bool connectionsActive: networkConnected
        || (BluetoothService.powered && BluetoothService.hasConnectedDevice)

    onOverflowTrayItemsChanged: {
        if (overflowTrayItems.length === 0) {
            ControlCenterService.trayOverflowOpen = false;
        }
    }

    anchors {
        top: true
        left: true
        right: true
    }

    margins {
        top: Theme.barTopMargin
    }

    implicitHeight: Theme.barHeight
    exclusiveZone: Theme.barHeight
    color: "transparent"

    // Click-through everywhere outside the 3 independent ceramic islands
    mask: Region {
        regions: [
            Region { item: leftIsland },
            Region { item: centerIsland },
            Region { item: rightIsland }
        ]
    }

    WlrLayershell.namespace: "kj-bar"
    WlrLayershell.layer: WlrLayer.Top

    SystemClock {
        id: systemClock
        precision: SystemClock.Minutes
    }

    // ========================================================================
    // ISLAND 1 — LEFT: Workspaces, Scroll<->Floating Toggle & Full Window Strip
    // ========================================================================
    Rectangle {
        id: leftIsland
        // Mathematical guard: Island 1 can NEVER collide with Island 2 (16px safety gap)
        readonly property real maxAvailableWidth: Math.max(
            220,
            Math.floor((barWindow.width - centerIsland.width) / 2) - Theme.barSideMargin - 16
        )

        anchors.left: parent.left
        anchors.leftMargin: Theme.barSideMargin
        anchors.top: parent.top
        height: Theme.barHeight
        width: Math.ceil(Math.min(maxAvailableWidth, leftRow.implicitWidth + (Theme.barRailPadding * 2)))
        radius: Theme.radiusRail
        color: Theme.barRailBg
        antialiasing: true

        CrispBorder {
            radius: Theme.radiusRail
            borderWidth: Theme.borderWidth
            borderColor: Theme.borderFrosted
            z: 20
        }

        Behavior on color {
            ColorAnimation { duration: Theme.animPopoverIn; easing.type: Easing.OutCubic }
        }

        function syncLeftBounds() {
            ControlCenterService.barBandY = Theme.barTopMargin;
            ControlCenterService.barBandH = height;
            ControlCenterService.leftIslandX = x;
            ControlCenterService.leftIslandW = width;
        }
        Component.onCompleted: Qt.callLater(syncLeftBounds)
        onXChanged: syncLeftBounds()
        onWidthChanged: syncLeftBounds()

        Row {
            id: leftRow
            anchors.left: parent.left
            anchors.leftMargin: Theme.barRailPadding
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.bentoSpacing

            // Workspaces + Scroll<->Floating toggle ([ 1 2 │ ⊞ ])
            Rectangle {
                id: wsModule
                height: Theme.barModuleHeight
                implicitWidth: wsBlockRow.implicitWidth + (Theme.barModuleInnerPad * 2)
                radius: Theme.radiusRailModule
                color: Theme.barModuleBg
                border.width: Theme.borderWidth
                border.color: Theme.railModuleBorder

                readonly property var wsModel: UmbrielService.workspacesForOutput(barWindow.screenName)
                readonly property int focusedWsIndex: {
                    for (let i = 0; i < wsModel.length; ++i) {
                        if (wsModel[i] && wsModel[i].focused) {
                            return i;
                        }
                    }
                    return -1;
                }
                readonly property Item focusedWsItem: (focusedWsIndex >= 0 && focusedWsIndex < workspaceRepeater.count)
                    ? workspaceRepeater.itemAt(focusedWsIndex)
                    : null

                Row {
                    id: wsBlockRow
                    anchors.centerIn: parent
                    spacing: 4

                    Item {
                        visible: workspaceRepeater.count > 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: wsRow.implicitWidth
                        height: Theme.barControlHeight

                        Rectangle {
                            id: activeWsPill
                            property bool ready: false
                            visible: Boolean(wsModule.focusedWsItem)
                            height: Theme.barControlHeight
                            radius: Theme.radiusRailControl
                            color: Theme.toneBarSurfaceActive
                            x: wsModule.focusedWsItem ? wsModule.focusedWsItem.x : 0
                            width: wsModule.focusedWsItem ? wsModule.focusedWsItem.width : Theme.barControlHeight

                            Behavior on x {
                                enabled: activeWsPill.ready && Theme.motionEnabled
                                NumberAnimation {
                                    duration: Theme.animPillSlide
                                    easing.type: Theme.motionLevel === "spring" ? Easing.OutBack : Easing.OutCubic
                                    easing.overshoot: 0.45
                                }
                            }

                            Behavior on width {
                                enabled: activeWsPill.ready && Theme.motionEnabled
                                NumberAnimation {
                                    duration: Theme.animPillSlide
                                    easing.type: Theme.motionLevel === "spring" ? Easing.OutBack : Easing.OutCubic
                                    easing.overshoot: 0.45
                                }
                            }

                            Component.onCompleted: {
                                Qt.callLater(function() {
                                    activeWsPill.ready = true;
                                });
                            }
                        }

                        Row {
                            id: wsRow
                            anchors.fill: parent
                            spacing: 3

                            Repeater {
                                id: workspaceRepeater
                                model: wsModule.wsModel

                                delegate: Rectangle {
                                    id: wsButton
                                    required property var modelData

                                    readonly property bool isFocused: Boolean(modelData && modelData.focused)
                                    readonly property bool isOccupied: Boolean(modelData && modelData.occupied)

                                    height: Theme.barControlHeight
                                    implicitWidth: Math.max(Theme.barControlHeight, wsLabel.implicitWidth + 10)
                                    radius: Theme.radiusRailControl
                                    color: isFocused
                                        ? "transparent"
                                        : (isOccupied ? Theme.toneBarSecondary : "transparent")

                                    StateOverlay {
                                        hovered: !wsButton.isFocused && wsMouseArea.containsMouse
                                        pressed: !wsButton.isFocused && wsMouseArea.pressed
                                    }

                                    UiText {
                                        id: wsLabel
                                        anchors.centerIn: parent
                                        role: "body"
                                        tabular: true
                                        text: wsButton.modelData ? (wsButton.modelData.name || String(wsButton.modelData.index)) : ""
                                        color: wsButton.isFocused
                                            ? Theme.barTextOnActive
                                            : (wsButton.isOccupied ? Theme.barTextPrimary : Theme.textMuted)
                                        font.weight: wsButton.isFocused ? Font.DemiBold : Font.Medium
                                    }

                                    MouseArea {
                                        id: wsMouseArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            ControlCenterService.hide();
                                            if (wsButton.modelData && wsButton.modelData.index !== undefined) {
                                                UmbrielService.switchToIndex(wsButton.modelData.index);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Full Open Windows Strip with 3-tier progressive auto-adjustment + horizontal overflow Flickable
            Flickable {
                id: windowStripHost
                visible: SettingsService.showActiveWindow
                    && (barWindow.workspaceWindows.length > 0 || SettingsService.barPinnedApps.length > 0)
                anchors.verticalCenter: parent.verticalCenter
                height: Theme.barModuleHeight
                width: Math.min(contentWidth, availableWindowsWidth)
                contentWidth: windowStripRow.implicitWidth
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick

                readonly property real availableWindowsWidth: Math.max(
                    64,
                    leftIsland.maxAvailableWidth - wsModule.implicitWidth - (Theme.barRailPadding * 2) - Theme.bentoSpacing
                )
                // Windows of the same app share one pill: { reps: first window id of each app,
                // in strip order; members: rep id -> every window id of that app }.
                // Shell windows (org.quickshell) group by what they are (Files, Settings...).
                readonly property var windowGroups: {
                    const list = barWindow.workspaceWindows;
                    const reps = [];
                    const members = {};
                    const repByKey = {};
                    for (let i = 0; i < list.length; ++i) {
                        const w = list[i];
                        if (!w || !w.id) {
                            continue;
                        }
                        const appId = String(w.appId || "");
                        const key = appId.length === 0
                            ? "id:" + w.id
                            : (appId.toLowerCase() === "org.quickshell" ? appId + "|" + (w.appName || w.title || "") : appId);
                        if (repByKey[key] === undefined) {
                            repByKey[key] = w.id;
                            reps.push(w.id);
                            members[w.id] = [w.id];
                        } else {
                            members[repByKey[key]].push(w.id);
                        }
                    }
                    // Strip order: pinned apps first, in pin order (an open one shows as its normal
                    // pill, a closed one as an icon slot "pin:<appId>"), then the other apps
                    const repByApp = {};
                    for (let i = 0; i < reps.length; ++i) {
                        const w = UmbrielService.allWindowsById[reps[i]];
                        const appLow = w ? String(w.appId || "").toLowerCase() : "";
                        if (appLow.length > 0 && appLow !== "org.quickshell" && repByApp[appLow] === undefined) {
                            repByApp[appLow] = reps[i];
                        }
                    }
                    const entries = [];
                    const placed = {};
                    let idlePins = 0;
                    const pins = SettingsService.barPinnedApps;
                    for (let i = 0; i < pins.length; ++i) {
                        if (pins[i].folder) {
                            entries.push("folder:" + pins[i].id);
                            idlePins++;
                            continue;
                        }
                        const rep = repByApp[pins[i].appId];
                        if (rep !== undefined) {
                            entries.push(rep);
                            placed[rep] = true;
                        } else {
                            entries.push("pin:" + pins[i].appId);
                            idlePins++;
                        }
                    }
                    for (let i = 0; i < reps.length; ++i) {
                        if (!placed[reps[i]]) {
                            entries.push(reps[i]);
                        }
                    }
                    return { reps: reps, members: members, entries: entries, idlePins: idlePins };
                }
                readonly property var groupMembers: windowGroups.members

                readonly property int winCount: windowGroups.reps.length
                readonly property int focusedWinIdx: {
                    const entries = windowGroups.entries;
                    for (let i = 0; i < entries.length; ++i) {
                        const ids = groupMembers[entries[i]] || [];
                        for (let j = 0; j < ids.length; ++j) {
                            const w = UmbrielService.allWindowsById[ids[j]];
                            if (w && w.focused && !w.minimized) {
                                return i;
                            }
                        }
                    }
                    return -1;
                }
                readonly property bool hasFocused: focusedWinIdx >= 0
                readonly property int inactiveCount: Math.max(0, winCount - (hasFocused ? 1 : 0))
                readonly property real totalGaps: Math.max(0, winCount - 1) * 4
                // Width left for window pills once the closed pinned apps' icon slots are placed
                readonly property real windowsBudget: Math.max(
                    64,
                    availableWindowsWidth - windowGroups.idlePins * (compactIconWidth + 4)
                )

                // Uniform natural cap in Tier 1 so clicking between windows never resizes pills or cuts the slide animation
                readonly property real activeNaturalCap: 212
                readonly property real inactiveNaturalCap: 212
                readonly property real inactiveMinReadable: 96
                readonly property real compactIconWidth: 30

                // 3-tier progressive compression budget
                readonly property real tier2ActiveBudget: Math.min(
                    activeNaturalCap,
                    Math.max(132, Math.floor(windowsBudget * 0.42))
                )
                readonly property real tier2InactiveEach: inactiveCount > 0
                    ? Math.floor((windowsBudget - (hasFocused ? tier2ActiveBudget : 0) - totalGaps) / inactiveCount)
                    : inactiveNaturalCap

                readonly property int compressionTier: {
                    const naturalSum = (hasFocused ? activeNaturalCap : 0) + (inactiveCount * inactiveNaturalCap) + totalGaps;
                    if (naturalSum <= windowsBudget) {
                        return 1; // Roomy: full App + Title on every pill
                    }
                    if (tier2InactiveEach >= inactiveMinReadable) {
                        return 2; // Medium: prioritize active pill, elide inactive titles first
                    }
                    return 3; // High density: inactive pills collapse to icon-only (30px), active stays expanded
                }

                readonly property bool compactInactive: compressionTier === 3
                readonly property real activeMaxWidth: {
                    if (compressionTier === 1) return activeNaturalCap;
                    if (compressionTier === 2) return tier2ActiveBudget;
                    const remForActive = windowsBudget - (inactiveCount * (compactIconWidth + 4));
                    return Math.min(activeNaturalCap, Math.max(116, remForActive));
                }
                readonly property real inactiveMaxWidth: {
                    if (compressionTier === 1) return inactiveNaturalCap;
                    if (compressionTier === 2) return Math.max(inactiveMinReadable, tier2InactiveEach);
                    return compactIconWidth;
                }

                readonly property Item focusedWinItem: (focusedWinIdx >= 0 && focusedWinIdx < winStripRepeater.count)
                    ? winStripRepeater.itemAt(focusedWinIdx)
                    : null

                function ensureFocusedVisible() {
                    if (!focusedWinItem || contentWidth <= width) {
                        contentX = 0;
                        return;
                    }
                    const leftEdge = focusedWinItem.x;
                    const rightEdge = focusedWinItem.x + focusedWinItem.width;
                    const maxScroll = Math.max(0, contentWidth - width);
                    if (leftEdge < contentX) {
                        contentX = Math.max(0, leftEdge - 4);
                    } else if (rightEdge > contentX + width) {
                        contentX = Math.min(maxScroll, rightEdge - width + 4);
                    }
                }

                onFocusedWinItemChanged: Qt.callLater(ensureFocusedVisible)
                onWidthChanged: Qt.callLater(ensureFocusedVisible)
                onContentWidthChanged: Qt.callLater(ensureFocusedVisible)

                Behavior on contentX {
                    NumberAnimation { duration: Theme.motionEnabled ? 140 : 0; easing.type: Easing.OutCubic }
                }

                // Translate vertical wheel into horizontal strip scrolling when overflowing
                WheelHandler {
                    enabled: windowStripHost.contentWidth > windowStripHost.width
                    onWheel: function(event) {
                        const delta = event.angleDelta.y !== 0 ? -event.angleDelta.y : -event.angleDelta.x;
                        const maxScroll = Math.max(0, windowStripHost.contentWidth - windowStripHost.width);
                        windowStripHost.contentX = Math.max(0, Math.min(maxScroll, windowStripHost.contentX + Math.round(delta * 0.6)));
                    }
                }

                readonly property var workspaceWindowIds: windowGroups.entries
                property var stableWindowIds: []

                onWorkspaceWindowIdsChanged: {
                    const next = workspaceWindowIds;
                    const prev = stableWindowIds;
                    let same = next.length === prev.length;
                    if (same) {
                        for (let i = 0; i < next.length; ++i) {
                            if (next[i] !== prev[i]) {
                                same = false;
                                break;
                            }
                        }
                    }
                    if (!same) {
                        // Snap activeWinPill across open/close + compositor focus handoff (~35ms)
                        // so it never drags across the clipped right edge or bounces from x = 0
                        activeWinPill.ready = false;
                        stableWindowIds = next;
                        activeWinSnapTimer.restart();
                    }
                }

                // One-shot settle timer (0% idle CPU) to re-enable focus-slide after window list mutations
                Timer {
                    id: activeWinSnapTimer
                    interval: 60
                    repeat: false
                    onTriggered: {
                        if (activeWinPill.visible) {
                            activeWinPill.ready = true;
                        }
                    }
                }

                // Sliding active window indicator pill (lives inside Flickable viewport -> always aligned across all 3 tiers)
                Rectangle {
                    id: activeWinPill
                    property bool ready: false
                    visible: Boolean(windowStripHost.focusedWinItem)
                    height: Theme.barModuleHeight
                    radius: Theme.radiusRailModule
                    color: Theme.toneBarActiveBg
                    // The focused app's pill is outlined in the accent colour
                    border.width: Theme.borderWidth
                    border.color: Theme.accent
                    x: windowStripHost.focusedWinItem ? windowStripHost.focusedWinItem.x : 0
                    width: windowStripHost.focusedWinItem ? windowStripHost.focusedWinItem.width : 0
                    z: 1

                    onVisibleChanged: {
                        if (!visible) {
                            ready = false;
                        } else if (!ready && !activeWinSnapTimer.running) {
                            activeWinSnapTimer.restart();
                        }
                    }

                    Behavior on x {
                        enabled: activeWinPill.ready && Theme.motionEnabled
                        NumberAnimation {
                            duration: Theme.animPillSlide
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on width {
                        enabled: activeWinPill.ready && Theme.motionEnabled
                        NumberAnimation {
                            duration: Theme.animPillSlide
                            easing.type: Easing.OutCubic
                        }
                    }

                    Component.onCompleted: {
                        Qt.callLater(function() {
                            activeWinPill.ready = true;
                        });
                    }
                }

                Row {
                    id: windowStripRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    z: 2

                    Repeater {
                        id: winStripRepeater
                        model: windowStripHost.stableWindowIds

                        // A window pill, or the icon slot of a pinned app that is not open here
                        delegate: Loader {
                            id: stripEntry
                            required property string modelData
                            sourceComponent: modelData.indexOf("pin:") === 0
                                ? pinSlotComp
                                : (modelData.indexOf("folder:") === 0 ? folderSlotComp : winPillComp)

                            Component {
                                id: winPillComp

                                Rectangle {
                                    id: winPill
                                    readonly property string modelData: stripEntry.modelData
                                    // Every window of this pill's app (just this one when it is alone)
                                    readonly property var groupIds: windowStripHost.groupMembers[modelData] || [modelData]
                                    readonly property int groupCount: groupIds.length
                                    readonly property bool isGroup: groupCount > 1
                                    readonly property string focusedMember: {
                                        for (let i = 0; i < groupIds.length; ++i) {
                                            const w = UmbrielService.allWindowsById[groupIds[i]];
                                            if (w && w.focused && !w.minimized) {
                                                return groupIds[i];
                                            }
                                        }
                                        return "";
                                    }
                                    // The pill shows the app's focused window, otherwise its first one
                                    readonly property var winData: UmbrielService.allWindowsById[focusedMember || modelData] || null

                                    // Tell the compositor where this pill sits, so minimizing one of its windows
                                    // shrinks it up into the pill instead of toward the bottom of the screen
                                    // (zwlr_foreign_toplevel set_rectangle). Re-sent only when something moves.
                                    function publishMinimizeTarget() {
                                        if (!visible || width <= 0 || height <= 0) {
                                            return;
                                        }
                                        const p = winPill.mapToItem(null, 0, 0);
                                        const r = Qt.rect(Math.round(p.x), Math.round(p.y), Math.round(width), Math.round(height));
                                        const screenName = barWindow.screen ? barWindow.screen.name : "";
                                        const tls = ToplevelManager.toplevels.values;
                                        for (let i = 0; i < groupIds.length; ++i) {
                                            const w = UmbrielService.allWindowsById[groupIds[i]];
                                            if (!w || (screenName.length > 0 && w.output.length > 0 && w.output !== screenName)) {
                                                continue;
                                            }
                                            for (let j = 0; j < tls.length; ++j) {
                                                const t = tls[j];
                                                if (t && t.appId === w.appId && (t.title || "").trim() === w.title) {
                                                    t.setRectangle(barWindow, r);
                                                }
                                            }
                                        }
                                    }
                                    function scheduleMinimizeTarget() {
                                        Qt.callLater(winPill.publishMinimizeTarget);
                                    }
                                    onXChanged: scheduleMinimizeTarget()
                                    onWidthChanged: scheduleMinimizeTarget()
                                    onVisibleChanged: scheduleMinimizeTarget()
                                    onGroupIdsChanged: scheduleMinimizeTarget()
                                    onWinDataChanged: scheduleMinimizeTarget()

                                    Connections {
                                        target: ToplevelManager.toplevels
                                        function onValuesChanged() { winPill.scheduleMinimizeTarget(); }
                                    }
                                    Connections {
                                        target: windowStripHost
                                        function onXChanged() { winPill.scheduleMinimizeTarget(); }
                                        function onWidthChanged() { winPill.scheduleMinimizeTarget(); }
                                    }

                                    readonly property bool isMinimized: {
                                        for (let i = 0; i < groupIds.length; ++i) {
                                            const w = UmbrielService.allWindowsById[groupIds[i]];
                                            if (!w || !w.minimized) {
                                                return false;
                                            }
                                        }
                                        return true;
                                    }
                                    readonly property bool isFocused: focusedMember.length > 0
                                    readonly property bool isCompactIconOnly: !isFocused && windowStripHost.compactInactive
                                    readonly property string appLabel: winData
                                        ? (winData.appName || winData.title || "")
                                        : ""
                                    // Shell windows titled "Archivos · Descargas" show just "Descargas" next to the app name
                                    readonly property string rawTitle: {
                                        const t = winData ? (winData.title || "") : "";
                                        const prefix = appLabel + " · ";
                                        return (appLabel.length > 0 && t.indexOf(prefix) === 0) ? t.substring(prefix.length) : t;
                                    }
                                    readonly property bool hasDistinctTitle: rawTitle.length > 0
                                        && rawTitle.toLowerCase() !== appLabel.toLowerCase()
                                    readonly property real maxCap: isFocused
                                        ? windowStripHost.activeMaxWidth
                                        : windowStripHost.inactiveMaxWidth
                                    readonly property real badgeWidth: isGroup ? 18 : 0
                                    readonly property real textBudget: Math.max(0, maxCap - 36 - badgeWidth - (isMinimized ? 16 : 0))
                                    readonly property real naturalTextWidth: textBudget > 16
                                        ? (pillAppLabel.implicitWidth + (hasDistinctTitle ? (14 + pillTitleLabel.implicitWidth) : 0))
                                        : 0
                                    readonly property real renderTextBudget: Math.max(
                                        0,
                                        width - 29 - badgeWidth - (isMinimized ? 18 : 0) - ((isHovered && !isCompactIconOnly && !isGroup) ? 24 : 7)
                                    )

                                    height: Theme.barModuleHeight
                                    implicitWidth: isCompactIconOnly
                                        ? windowStripHost.compactIconWidth + (isGroup ? 10 : 0)
                                        : Math.ceil(Math.min(maxCap, (textBudget > 16 ? (36 + Math.min(naturalTextWidth, textBudget)) : 30) + badgeWidth + (isMinimized ? 18 : 0)))
                                    radius: Theme.radiusRailModule
                                    // Transparent fill on inactive pills keeps sliding activeWinPill (z: 1) visible across siblings with zero blink
                                    color: isMinimized ? Theme.toneBarSecondary : "transparent"
                                    border.width: isFocused ? 0 : Theme.borderWidth
                                    border.color: Theme.railModuleBorder
                                    opacity: isMinimized ? 0.52 : 1.0
                                    clip: true

                                    Behavior on opacity {
                                        enabled: Theme.motionEnabled
                                        NumberAnimation {
                                            duration: Math.round(260 * Theme.motionScale)
                                            easing.type: Easing.OutCubic
                                        }
                                    }

                                    property bool _minPulseReady: false
                                    Component.onCompleted: {
                                        _minPulseReady = true;
                                        scheduleMinimizeTarget();
                                    }
                                    onIsMinimizedChanged: {
                                        if (!_minPulseReady || !Theme.motionEnabled) {
                                            return;
                                        }
                                        if (isMinimized) {
                                            restoreGlintAnim.stop();
                                            restoreGlintBorder.opacity = 0.0;
                                        } else {
                                            restoreGlintAnim.restart();
                                        }
                                    }

                                    // Option A (Ceramic Ink): calm Coral border glint on restore (zero bounce, zero transparent-color flash)
                                    Rectangle {
                                        id: restoreGlintBorder
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: "transparent"
                                        border.width: 1.5
                                        border.color: Theme.accent
                                        opacity: 0.0
                                        z: 8

                                        SequentialAnimation {
                                            id: restoreGlintAnim
                                            NumberAnimation {
                                                target: restoreGlintBorder
                                                property: "opacity"
                                                from: 0.0
                                                to: 0.85
                                                duration: Math.max(60, Math.round(120 * Theme.motionScale))
                                                easing.type: Easing.OutCubic
                                            }
                                            PauseAnimation {
                                                duration: Math.max(30, Math.round(80 * Theme.motionScale))
                                            }
                                            NumberAnimation {
                                                target: restoreGlintBorder
                                                property: "opacity"
                                                from: 0.85
                                                to: 0.0
                                                duration: Math.max(140, Math.round(340 * Theme.motionScale))
                                                easing.type: Easing.OutCubic
                                            }
                                        }
                                    }

                                    readonly property bool isHovered: winPillMouse.containsMouse || (winCloseOverlay.visible && winCloseMouse.containsMouse)

                                    // Hovering a grouped pill lists the app's windows below it
                                    property bool groupMenuOpen: false
                                    // Once opened, the list's popup stays mapped (empty, no input), as the
                                    // pinned folders' drop-down does
                                    property bool groupMenuWarm: false
                                    onGroupMenuOpenChanged: if (groupMenuOpen) groupMenuWarm = true
                                    // 0 = folded up under the pill, 1 = fully dropped down
                                    property real groupMenuReveal: (groupMenuOpen && isGroup) ? 1.0 : 0.0
                                    Behavior on groupMenuReveal {
                                        enabled: Theme.motionEnabled
                                        NumberAnimation {
                                            duration: winPill.groupMenuOpen ? Math.round(260 * Theme.motionScale) : Math.round(140 * Theme.motionScale)
                                            easing.type: winPill.groupMenuOpen ? Easing.OutQuint : Easing.InQuad
                                        }
                                    }
                                    readonly property bool groupMenuHovered: winPillMouse.containsMouse || groupMenuHover.hovered
                                    onGroupMenuHoveredChanged: {
                                        if (!isGroup) {
                                            return;
                                        }
                                        if (groupMenuHovered) {
                                            groupMenuCloseTimer.stop();
                                            if (!groupMenuOpen) {
                                                groupMenuOpenTimer.restart();
                                            }
                                        } else {
                                            groupMenuOpenTimer.stop();
                                            groupMenuCloseTimer.restart();
                                        }
                                    }
                                    onIsGroupChanged: {
                                        if (!isGroup) {
                                            groupMenuOpen = false;
                                        }
                                    }
                                    Timer {
                                        id: groupMenuOpenTimer
                                        interval: 150
                                        onTriggered: winPill.groupMenuOpen = winPill.isGroup
                                    }
                                    Timer {
                                        id: groupMenuCloseTimer
                                        interval: 260
                                        onTriggered: winPill.groupMenuOpen = false
                                    }

                                    MouseArea {
                                        id: winPillMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: function(mouse) {
                                            if (mouse.button === Qt.RightButton) {
                                                if (winPill.winData && winPill.winData.id) {
                                                    winPill.groupMenuOpen = false;
                                                    const pos = winPill.mapToItem(null, winPill.width / 2, winPill.height);
                                                    const pillAppId = String(winPill.winData.appId || "").toLowerCase();
                                                    ControlCenterService.openAppMenu({
                                                        kind: "app",
                                                        appId: pillAppId,
                                                        entryId: winPill.winData.entryId || "",
                                                        windowId: winPill.winData.id,
                                                        folderId: SettingsService.folderOfApp(pillAppId),
                                                        title: winPill.appLabel
                                                    }, pos.x, barWindow.screen);
                                                }
                                                return;
                                            }
                                            ControlCenterService.hide();
                                            if (!winPill.winData || !winPill.winData.id) {
                                                return;
                                            }
                                            if (mouse.button === Qt.MiddleButton) {
                                                UmbrielService.closeWindow(winPill.winData.id);
                                                return;
                                            }
                                            if (winPill.isGroup) {
                                                // Grouped app: bring up the next of its windows
                                                winPill.groupMenuOpen = false;
                                                const ids = winPill.groupIds;
                                                const cur = ids.indexOf(winPill.focusedMember);
                                                const nextId = ids[(cur + 1) % ids.length];
                                                const nextWin = UmbrielService.allWindowsById[nextId];
                                                if (nextWin && nextWin.minimized) {
                                                    UmbrielService.restoreWindow(nextId);
                                                } else {
                                                    UmbrielService.focusWindow(nextId);
                                                }
                                                return;
                                            }
                                            if (winPill.isMinimized) {
                                                UmbrielService.restoreWindow(winPill.winData.id);
                                            } else if (winPill.isFocused) {
                                                UmbrielService.minimizeWindow(winPill.winData.id);
                                            } else {
                                                UmbrielService.focusWindow(winPill.winData.id);
                                            }
                                        }
                                    }

                                    // Clips text cleanly left of the hover close button without changing winPill.implicitWidth or painting a fake backdrop
                                    Item {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.right: parent.right
                                        anchors.rightMargin: (winPill.isHovered && !winPill.isCompactIconOnly) ? 24 : 0
                                        clip: true

                                        Row {
                                            id: winPillRow
                                            anchors.centerIn: winPill.isCompactIconOnly ? parent : undefined
                                            anchors.left: winPill.isCompactIconOnly ? undefined : parent.left
                                            anchors.leftMargin: winPill.isCompactIconOnly ? 0 : 7
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: winPill.isCompactIconOnly ? 0 : 6

                                        // App .desktop icon (Lucide fallback only)
                                        Item {
                                            width: 16
                                            height: 16
                                            anchors.verticalCenter: parent.verticalCenter

                                            Image {
                                                id: pillAppIcon
                                                anchors.fill: parent
                                                visible: Boolean(winPill.winData && winPill.winData.iconPath) && status === Image.Ready
                                                source: (winPill.winData && winPill.winData.iconPath) ? winPill.winData.iconPath : ""
                                                sourceSize: Qt.size(Math.round(16 * barWindow.dpr), Math.round(16 * barWindow.dpr))
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                                mipmap: false
                                            }

                                            Icon {
                                                anchors.centerIn: parent
                                                visible: !pillAppIcon.visible
                                                name: (winPill.winData && winPill.winData.svgIcon)
                                                    ? winPill.winData.svgIcon
                                                    : "layout-grid"
                                                size: 16
                                                color: winPill.isFocused
                                                    ? Theme.barTextOnActive
                                                    : (winPill.isMinimized ? Theme.textMuted : Theme.barTextPrimary)
                                            }
                                        }

                                        // Number of windows when the app's windows are grouped
                                        Rectangle {
                                            visible: winPill.isGroup
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: Math.max(14, groupCountLabel.implicitWidth + 6)
                                            height: 14
                                            radius: 7
                                            color: winPill.isFocused ? Theme.accentSubtle : Theme.toneBarSecondary
                                            border.width: Theme.borderWidth
                                            border.color: winPill.isFocused ? Theme.accentBorder : Theme.railModuleBorder

                                            UiText {
                                                id: groupCountLabel
                                                anchors.centerIn: parent
                                                role: "micro"
                                                font.weight: Font.DemiBold
                                                text: String(winPill.groupCount)
                                                color: winPill.isFocused ? Theme.accent : Theme.barTextPrimary
                                            }
                                        }

                                        // App name (DemiBold) + distinct window title (elides cleanly with '...' left of hover close button)
                                        Row {
                                            id: winTextRow
                                            visible: !winPill.isCompactIconOnly && winPill.renderTextBudget > 16
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 4
                                            width: Math.min(implicitWidth, winPill.renderTextBudget)
                                            clip: true

                                            UiText {
                                                id: pillAppLabel
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: Math.min(
                                                    implicitWidth,
                                                    winPill.hasDistinctTitle && winPill.renderTextBudget > 90
                                                        ? Math.min(104, winPill.renderTextBudget * 0.56)
                                                        : winPill.renderTextBudget
                                                )
                                                role: "title"
                                                font.weight: Font.DemiBold
                                                text: winPill.appLabel
                                                color: winPill.isFocused
                                                    ? Theme.barTextOnActive
                                                    : (winPill.isMinimized ? Theme.textMuted : Theme.barTextPrimary)
                                                elide: Text.ElideRight

                                                Behavior on color {
                                                    ColorAnimation { duration: Theme.motionEnabled ? 120 : 0; easing.type: Easing.OutCubic }
                                                }
                                            }

                                            UiText {
                                                visible: winPill.hasDistinctTitle && (winPill.renderTextBudget - pillAppLabel.width) > 28
                                                anchors.verticalCenter: parent.verticalCenter
                                                role: "body"
                                                text: "·"
                                                color: winPill.isFocused ? Theme.textOnActiveMuted : Theme.textMuted
                                            }

                                            UiText {
                                                id: pillTitleLabel
                                                visible: winPill.hasDistinctTitle && (winPill.renderTextBudget - pillAppLabel.width) > 28
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: Math.min(implicitWidth, Math.max(0, winPill.renderTextBudget - pillAppLabel.width - 14))
                                                role: "body"
                                                font.weight: Font.Normal
                                                text: winPill.rawTitle
                                                color: winPill.isFocused
                                                    ? Theme.textOnActiveMuted
                                                    : (winPill.isMinimized ? Theme.textMuted : Theme.textSecondary)
                                                elide: Text.ElideRight

                                                Behavior on color {
                                                    ColorAnimation { duration: Theme.motionEnabled ? 120 : 0; easing.type: Easing.OutCubic }
                                                }
                                            }
                                        }

                                        // Clean inline minimized badge (zero collision with text descenders)
                                        Icon {
                                            visible: winPill.isMinimized && !winPill.isCompactIconOnly
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: "minus"
                                            size: 12
                                            color: Theme.textMuted
                                        }
                                        }
                                    }

                                    // Windows of a grouped app, shown while hovering its pill: click one to bring it up
                                    PopupWindow {
                                        id: groupMenu
                                        visible: winPill.isGroup && winPill.groupMenuWarm
                                        mask: Region {
                                            item: groupMenuBody.visible ? groupMenuBody : null
                                        }
                                        anchor.item: winPill
                                        anchor.rect.x: 0
                                        anchor.rect.y: winPill.height + 6
                                        anchor.rect.width: 1
                                        anchor.rect.height: 1
                                        // As wide as the app's pill (icon-only pills in a crowded bar still get room to read)
                                        implicitWidth: Math.max(Math.round(winPill.width), 160)
                                        implicitHeight: groupMenuCol.implicitHeight + 12
                                        color: "transparent"

                                        // Unrolls from the top like a blind: the list stays put and is uncovered
                                        // top to bottom (a few pixels show at once so it never starts from nothing)
                                        Item {
                                            id: groupMenuBody
                                            visible: winPill.groupMenuOpen || winPill.groupMenuReveal > 0.001
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            height: winPill.groupMenuReveal >= 0.999
                                                ? parent.height
                                                : Math.round(8 + (parent.height - 8) * winPill.groupMenuReveal)
                                            clip: true

                                        Rectangle {
                                            width: parent.width
                                            height: groupMenu.implicitHeight
                                            y: -6 * (1.0 - winPill.groupMenuReveal)
                                            opacity: Math.min(1.0, 0.2 + 1.6 * winPill.groupMenuReveal)
                                            radius: Theme.bentoCardRadius
                                            color: Theme.toneMenuBg
                                            border.width: Theme.borderWidth
                                            border.color: Theme.borderFrosted

                                            HoverHandler {
                                                id: groupMenuHover
                                            }

                                            Column {
                                                id: groupMenuCol
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.top: parent.top
                                                anchors.margins: 6
                                                spacing: 2

                                                Repeater {
                                                    model: winPill.groupIds

                                                    delegate: Rectangle {
                                                        id: groupRow
                                                        required property string modelData
                                                        readonly property var w: UmbrielService.allWindowsById[modelData] || null
                                                        readonly property bool rowFocused: Boolean(w && w.focused && !w.minimized)
                                                        width: groupMenuCol.width
                                                        height: 30
                                                        radius: Theme.bentoRowRadius
                                                        color: rowFocused ? Theme.toneBarActiveBg : "transparent"
                                                        opacity: (w && w.minimized) ? 0.6 : 1.0

                                                        StateOverlay {
                                                            hovered: groupRowMouse.containsMouse
                                                            pressed: groupRowMouse.pressed
                                                        }

                                                        MouseArea {
                                                            id: groupRowMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: function(mouse) {
                                                                ControlCenterService.hide();
                                                                if (mouse.button === Qt.MiddleButton) {
                                                                    UmbrielService.closeWindow(groupRow.modelData);
                                                                    return;
                                                                }
                                                                winPill.groupMenuOpen = false;
                                                                if (groupRow.w && groupRow.w.minimized) {
                                                                    UmbrielService.restoreWindow(groupRow.modelData);
                                                                } else {
                                                                    UmbrielService.focusWindow(groupRow.modelData);
                                                                }
                                                            }
                                                        }

                                                        Item {
                                                            id: groupRowIcon
                                                            anchors.left: parent.left
                                                            anchors.leftMargin: 8
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            width: 16
                                                            height: 16

                                                            Image {
                                                                id: groupRowImage
                                                                anchors.fill: parent
                                                                visible: Boolean(groupRow.w && groupRow.w.iconPath) && status === Image.Ready
                                                                source: (groupRow.w && groupRow.w.iconPath) ? groupRow.w.iconPath : ""
                                                                sourceSize: Qt.size(Math.round(16 * barWindow.dpr), Math.round(16 * barWindow.dpr))
                                                                fillMode: Image.PreserveAspectFit
                                                                smooth: true
                                                            }

                                                            Icon {
                                                                anchors.centerIn: parent
                                                                visible: !groupRowImage.visible
                                                                name: (groupRow.w && groupRow.w.svgIcon) ? groupRow.w.svgIcon : "layout-grid"
                                                                size: 16
                                                                color: Theme.textPrimary
                                                            }
                                                        }

                                                        UiText {
                                                            anchors.left: groupRowIcon.right
                                                            anchors.leftMargin: 8
                                                            anchors.right: groupRowClose.left
                                                            anchors.rightMargin: 6
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            role: "body"
                                                            font.weight: groupRow.rowFocused ? Font.DemiBold : Font.Normal
                                                            // "Archivos · Descargas" -> "Descargas": the app is already named on the pill
                                                            text: {
                                                                if (!groupRow.w) {
                                                                    return "";
                                                                }
                                                                const t = groupRow.w.title || "";
                                                                const prefix = (groupRow.w.appName || "") + " · ";
                                                                if (prefix.length > 3 && t.indexOf(prefix) === 0) {
                                                                    return t.substring(prefix.length);
                                                                }
                                                                return t || groupRow.w.appName || "";
                                                            }
                                                            color: Theme.textPrimary
                                                            elide: Text.ElideRight
                                                        }

                                                        Rectangle {
                                                            id: groupRowClose
                                                            anchors.right: parent.right
                                                            anchors.rightMargin: 6
                                                            anchors.verticalCenter: parent.verticalCenter
                                                            width: 18
                                                            height: 18
                                                            radius: 5
                                                            color: groupRowCloseMouse.containsMouse ? Theme.accentSubtle : "transparent"
                                                            opacity: (groupRowMouse.containsMouse || groupRowCloseMouse.containsMouse) ? 1.0 : 0.0

                                                            Icon {
                                                                anchors.centerIn: parent
                                                                name: "x"
                                                                size: 11
                                                                color: groupRowCloseMouse.containsMouse ? Theme.accent : Theme.textSecondary
                                                            }

                                                            MouseArea {
                                                                id: groupRowCloseMouse
                                                                anchors.fill: parent
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: UmbrielService.closeWindow(groupRow.modelData)
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                        }
                                    }

                                    // Hover-revealed lateral close button (pure transparent overlay; zero backdrop seam or color mismatch)
                                    Item {
                                        id: winCloseOverlay
                                        visible: !winPill.isCompactIconOnly && !winPill.isGroup
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 1
                                        width: 24
                                        z: 5
                                        opacity: winPill.isHovered ? 1.0 : 0.0
                                        enabled: winPill.isHovered

                                        Behavior on opacity {
                                            enabled: Theme.motionEnabled
                                            NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                                        }

                                        Rectangle {
                                            id: winCloseBtn
                                            anchors.right: parent.right
                                            anchors.rightMargin: 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 18
                                            height: 18
                                            radius: 5
                                            color: winCloseMouse.containsMouse ? Theme.accentSubtle : "transparent"
                                            scale: winCloseMouse.pressed ? 0.88 : (winPill.isHovered ? 1.0 : 0.85)

                                            Behavior on color {
                                                ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                            }
                                            Behavior on scale {
                                                enabled: Theme.motionEnabled
                                                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                                            }

                                            Icon {
                                                anchors.centerIn: parent
                                                name: "x"
                                                size: 11
                                                color: winCloseMouse.containsMouse
                                                    ? Theme.accent
                                                    : (winPill.isFocused ? Theme.textOnActiveMuted : Theme.textSecondary)
                                            }

                                            MouseArea {
                                                id: winCloseMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    ControlCenterService.hide();
                                                    if (winPill.winData && winPill.winData.id) {
                                                        UmbrielService.closeWindow(winPill.winData.id);
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Component {
                                id: pinSlotComp

                                Rectangle {
                                    id: pinSlot
                                    readonly property string appId: stripEntry.modelData.substring(4)
                                    readonly property var pin: {
                                        const pins = SettingsService.barPinnedApps;
                                        for (let i = 0; i < pins.length; ++i) {
                                            if (pins[i].appId === appId) {
                                                return pins[i];
                                            }
                                        }
                                        return null;
                                    }
                                    readonly property var meta: UmbrielService.resolveAppMeta(appId, "")
                                    // A window of the app on another workspace or monitor: a click goes to it
                                    readonly property string openElsewhereId: {
                                        const all = UmbrielService.allWindows;
                                        for (let i = 0; i < all.length; ++i) {
                                            if (all[i] && String(all[i].appId || "").toLowerCase() === appId) {
                                                return all[i].id;
                                            }
                                        }
                                        return "";
                                    }
                                    // Dimmed while the app starts (until its window replaces this slot)
                                    property bool launching: false

                                    height: Theme.barModuleHeight
                                    implicitWidth: windowStripHost.compactIconWidth
                                    radius: Theme.radiusRailModule
                                    color: "transparent"
                                    border.width: Theme.borderWidth
                                    border.color: Theme.railModuleBorder

                                    StateOverlay {
                                        hovered: pinSlotMouse.containsMouse
                                        pressed: pinSlotMouse.pressed
                                    }

                                    Timer {
                                        id: launchTimeout
                                        interval: 6000
                                        onTriggered: pinSlot.launching = false
                                    }

                                    Item {
                                        anchors.centerIn: parent
                                        width: 16
                                        height: 16
                                        opacity: pinSlot.launching ? 0.4 : 1.0

                                        Behavior on opacity {
                                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                        }

                                        Image {
                                            id: pinSlotIcon
                                            anchors.fill: parent
                                            visible: Boolean(pinSlot.meta.iconPath) && status === Image.Ready
                                            source: pinSlot.meta.iconPath || ""
                                            sourceSize: Qt.size(Math.round(16 * barWindow.dpr), Math.round(16 * barWindow.dpr))
                                            fillMode: Image.PreserveAspectFit
                                            smooth: true
                                        }

                                        Icon {
                                            anchors.centerIn: parent
                                            visible: !pinSlotIcon.visible
                                            name: "layout-grid"
                                            size: 16
                                            color: Theme.barTextPrimary
                                        }
                                    }

                                    // Open on another workspace or monitor
                                    Rectangle {
                                        visible: pinSlot.openElsewhereId.length > 0
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 3
                                        width: 4
                                        height: 4
                                        radius: 2
                                        color: Theme.accent
                                    }

                                    MouseArea {
                                        id: pinSlotMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: function(mouse) {
                                            if (mouse.button === Qt.RightButton) {
                                                const pos = pinSlot.mapToItem(null, pinSlot.width / 2, pinSlot.height);
                                                ControlCenterService.openAppMenu({
                                                    kind: "app",
                                                    appId: pinSlot.appId,
                                                    entryId: pinSlot.pin ? pinSlot.pin.entryId : "",
                                                    windowId: "",
                                                    title: pinSlot.meta.appName || ""
                                                }, pos.x, barWindow.screen);
                                                return;
                                            }
                                            ControlCenterService.hide();
                                            if (pinSlot.openElsewhereId.length > 0) {
                                                const w = UmbrielService.allWindowsById[pinSlot.openElsewhereId];
                                                if (w && w.minimized) {
                                                    UmbrielService.restoreWindow(pinSlot.openElsewhereId);
                                                } else {
                                                    UmbrielService.focusWindow(pinSlot.openElsewhereId);
                                                }
                                                return;
                                            }
                                            if (pinSlot.launching || !pinSlot.pin) {
                                                return;
                                            }
                                            pinSlot.launching = true;
                                            launchTimeout.restart();
                                            LauncherService.launchById(pinSlot.pin.entryId);
                                        }
                                    }
                                }
                            }

                            Component {
                                id: folderSlotComp

                                Rectangle {
                                    id: folderSlot
                                    readonly property string folderId: stripEntry.modelData.substring(7)
                                    readonly property var folder: {
                                        const pins = SettingsService.barPinnedApps;
                                        for (let i = 0; i < pins.length; ++i) {
                                            if (pins[i].folder && pins[i].id === folderId) {
                                                return pins[i];
                                            }
                                        }
                                        return null;
                                    }
                                    readonly property var apps: folder ? folder.apps : []

                                    // First window of the app open anywhere, "" when it is closed
                                    function openWindowOf(appId) {
                                        const all = UmbrielService.allWindows;
                                        for (let i = 0; i < all.length; ++i) {
                                            if (all[i] && String(all[i].appId || "").toLowerCase() === appId) {
                                                return all[i].id;
                                            }
                                        }
                                        return "";
                                    }

                                    function openApp(app) {
                                        ControlCenterService.hide();
                                        folderSlot.menuOpen = false;
                                        const winId = openWindowOf(app.appId);
                                        if (winId.length > 0) {
                                            const w = UmbrielService.allWindowsById[winId];
                                            if (w && w.minimized) {
                                                UmbrielService.restoreWindow(winId);
                                            } else {
                                                UmbrielService.focusWindow(winId);
                                            }
                                            return;
                                        }
                                        LauncherService.launchById(app.entryId);
                                    }

                                    height: Theme.barModuleHeight
                                    implicitWidth: windowStripHost.compactIconWidth
                                    radius: Theme.radiusRailModule
                                    color: menuOpen ? Theme.toneBarSecondary : "transparent"
                                    border.width: Theme.borderWidth
                                    border.color: Theme.railModuleBorder

                                    StateOverlay {
                                        hovered: folderSlotMouse.containsMouse
                                        pressed: folderSlotMouse.pressed
                                    }

                                    readonly property string customIcon: folder ? (folder.icon || "") : ""

                                    // The icon chosen for the folder
                                    Icon {
                                        anchors.centerIn: parent
                                        visible: folderSlot.customIcon.length > 0
                                        name: folderSlot.customIcon
                                        size: 16
                                        color: folderSlot.menuOpen ? Theme.accent : Theme.barTextPrimary
                                    }

                                    // Otherwise up to four of the folder's app icons, two by two
                                    Grid {
                                        visible: folderSlot.customIcon.length === 0
                                        anchors.centerIn: parent
                                        columns: 2
                                        spacing: 2

                                        Repeater {
                                            model: folderSlot.apps.slice(0, 4)

                                            delegate: Item {
                                                id: miniIcon
                                                required property var modelData
                                                readonly property var meta: UmbrielService.resolveAppMeta(modelData.appId, "")
                                                width: 9
                                                height: 9

                                                Image {
                                                    id: miniIconImage
                                                    anchors.fill: parent
                                                    visible: Boolean(miniIcon.meta.iconPath) && status === Image.Ready
                                                    source: miniIcon.meta.iconPath || ""
                                                    sourceSize: Qt.size(Math.round(9 * barWindow.dpr), Math.round(9 * barWindow.dpr))
                                                    fillMode: Image.PreserveAspectFit
                                                    smooth: true
                                                }

                                                Rectangle {
                                                    anchors.fill: parent
                                                    visible: !miniIconImage.visible
                                                    radius: 2
                                                    color: Theme.barTextPrimary
                                                    opacity: 0.35
                                                }
                                            }
                                        }
                                    }

                                    // Hovering the folder drops its apps down below it
                                    property bool menuOpen: false
                                    // Once opened, the drop-down's popup stays mapped (empty, no input) so the
                                    // next opens skip creating a surface, which held the first frames
                                    property bool menuWarm: false
                                    onMenuOpenChanged: if (menuOpen) menuWarm = true
                                    property real menuReveal: menuOpen ? 1.0 : 0.0
                                    Behavior on menuReveal {
                                        enabled: Theme.motionEnabled
                                        NumberAnimation {
                                            duration: folderSlot.menuOpen ? Math.round(260 * Theme.motionScale) : Math.round(140 * Theme.motionScale)
                                            easing.type: folderSlot.menuOpen ? Easing.OutQuint : Easing.InQuad
                                        }
                                    }
                                    readonly property bool menuHovered: folderSlotMouse.containsMouse || folderMenuHover.hovered
                                    onMenuHoveredChanged: {
                                        if (menuHovered) {
                                            folderMenuCloseTimer.stop();
                                            if (!menuOpen) {
                                                folderMenuOpenTimer.restart();
                                            }
                                        } else {
                                            folderMenuOpenTimer.stop();
                                            folderMenuCloseTimer.restart();
                                        }
                                    }
                                    Timer {
                                        id: folderMenuOpenTimer
                                        interval: 150
                                        onTriggered: folderSlot.menuOpen = folderSlot.apps.length > 0
                                    }
                                    Timer {
                                        id: folderMenuCloseTimer
                                        interval: 260
                                        onTriggered: folderSlot.menuOpen = false
                                    }

                                    MouseArea {
                                        id: folderSlotMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: function(mouse) {
                                            if (mouse.button === Qt.RightButton) {
                                                folderSlot.menuOpen = false;
                                                const pos = folderSlot.mapToItem(null, folderSlot.width / 2, folderSlot.height);
                                                ControlCenterService.openAppMenu({
                                                    kind: "folder",
                                                    folderId: folderSlot.folderId,
                                                    title: folderSlot.folder ? folderSlot.folder.name : ""
                                                }, pos.x, barWindow.screen);
                                                return;
                                            }
                                            folderMenuOpenTimer.stop();
                                            folderSlot.menuOpen = folderSlot.apps.length > 0;
                                        }
                                    }

                                    PopupWindow {
                                        id: folderMenu
                                        visible: folderSlot.menuWarm
                                        mask: Region {
                                            item: folderMenuBody.visible ? folderMenuBody : null
                                        }
                                        anchor.item: folderSlot
                                        anchor.rect.x: 0
                                        anchor.rect.y: folderSlot.height + 6
                                        anchor.rect.width: 1
                                        anchor.rect.height: 1
                                        implicitWidth: 200
                                        implicitHeight: folderMenuCol.implicitHeight + 12
                                        color: "transparent"

                                        // Unrolls from the top like a blind, as the grouped windows list does
                                        Item {
                                            id: folderMenuBody
                                            visible: folderSlot.menuOpen || folderSlot.menuReveal > 0.001
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.top: parent.top
                                            height: folderSlot.menuReveal >= 0.999
                                                ? parent.height
                                                : Math.round(8 + (parent.height - 8) * folderSlot.menuReveal)
                                            clip: true

                                            Rectangle {
                                                width: parent.width
                                                height: folderMenu.implicitHeight
                                                y: -6 * (1.0 - folderSlot.menuReveal)
                                                opacity: Math.min(1.0, 0.2 + 1.6 * folderSlot.menuReveal)
                                                radius: Theme.bentoCardRadius
                                                color: Theme.toneMenuBg
                                                border.width: Theme.borderWidth
                                                border.color: Theme.borderFrosted

                                                HoverHandler {
                                                    id: folderMenuHover
                                                }

                                                Column {
                                                    id: folderMenuCol
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.top: parent.top
                                                    anchors.margins: 6
                                                    spacing: 2

                                                    UiText {
                                                        width: parent.width
                                                        height: 22
                                                        leftPadding: 8
                                                        rightPadding: 8
                                                        verticalAlignment: Text.AlignVCenter
                                                        role: "caption"
                                                        font.weight: Font.DemiBold
                                                        text: folderSlot.folder ? folderSlot.folder.name : ""
                                                        color: Theme.textMuted
                                                        elide: Text.ElideRight
                                                    }

                                                    Repeater {
                                                        model: folderSlot.apps

                                                        delegate: Rectangle {
                                                            id: folderRow
                                                            required property var modelData
                                                            readonly property var meta: UmbrielService.resolveAppMeta(modelData.appId, "")
                                                            readonly property bool isOpen: UmbrielService.allWindows.length >= 0
                                                                && folderSlot.openWindowOf(modelData.appId).length > 0
                                                            width: folderMenuCol.width
                                                            height: 30
                                                            radius: Theme.bentoRowRadius
                                                            color: "transparent"

                                                            StateOverlay {
                                                                hovered: folderRowMouse.containsMouse
                                                                pressed: folderRowMouse.pressed
                                                            }

                                                            MouseArea {
                                                                id: folderRowMouse
                                                                anchors.fill: parent
                                                                hoverEnabled: true
                                                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: function(mouse) {
                                                                    if (mouse.button === Qt.RightButton) {
                                                                        folderSlot.menuOpen = false;
                                                                        const pos = folderSlot.mapToItem(null, folderSlot.width / 2, folderSlot.height);
                                                                        ControlCenterService.openAppMenu({
                                                                            kind: "app",
                                                                            appId: folderRow.modelData.appId,
                                                                            entryId: folderRow.modelData.entryId,
                                                                            windowId: "",
                                                                            folderId: folderSlot.folderId,
                                                                            title: folderRow.meta.appName || ""
                                                                        }, pos.x, barWindow.screen);
                                                                        return;
                                                                    }
                                                                    folderSlot.openApp(folderRow.modelData);
                                                                }
                                                            }

                                                            Item {
                                                                id: folderRowIcon
                                                                anchors.left: parent.left
                                                                anchors.leftMargin: 8
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                width: 16
                                                                height: 16

                                                                Image {
                                                                    id: folderRowImage
                                                                    anchors.fill: parent
                                                                    visible: Boolean(folderRow.meta.iconPath) && status === Image.Ready
                                                                    source: folderRow.meta.iconPath || ""
                                                                    sourceSize: Qt.size(Math.round(16 * barWindow.dpr), Math.round(16 * barWindow.dpr))
                                                                    fillMode: Image.PreserveAspectFit
                                                                    smooth: true
                                                                }

                                                                Icon {
                                                                    anchors.centerIn: parent
                                                                    visible: !folderRowImage.visible
                                                                    name: "layout-grid"
                                                                    size: 16
                                                                    color: Theme.textPrimary
                                                                }
                                                            }

                                                            UiText {
                                                                anchors.left: folderRowIcon.right
                                                                anchors.leftMargin: 8
                                                                anchors.right: folderRowDot.left
                                                                anchors.rightMargin: 6
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                role: "body"
                                                                text: folderRow.meta.appName || folderRow.modelData.appId
                                                                color: Theme.textPrimary
                                                                elide: Text.ElideRight
                                                            }

                                                            // Open somewhere
                                                            Rectangle {
                                                                id: folderRowDot
                                                                anchors.right: parent.right
                                                                anchors.rightMargin: 10
                                                                anchors.verticalCenter: parent.verticalCenter
                                                                width: 5
                                                                height: 5
                                                                radius: 2.5
                                                                color: Theme.accent
                                                                visible: folderRow.isOpen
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
            }
        }
    }

    // ========================================================================
    // ISLAND 2 — EXACT CENTER: Clock, Weather & Notification Bell
    // ========================================================================
    Rectangle {
        id: centerIsland
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        height: Theme.barHeight
        width: Math.ceil(centerBlock.implicitWidth + (Theme.barRailPadding * 2))
        radius: Theme.radiusRail
        color: Theme.barRailBg
        antialiasing: true

        CrispBorder {
            radius: Theme.radiusRail
            borderWidth: Theme.borderWidth
            borderColor: Theme.borderFrosted
            z: 20
        }

        Behavior on color {
            ColorAnimation { duration: Theme.animPopoverIn; easing.type: Easing.OutCubic }
        }

        function syncCenterAnchors() {
            ControlCenterService.centerIslandX = x;
            ControlCenterService.centerIslandW = width;
            NotificationService.barWidth = width;
            if (!bellButton) {
                return;
            }
            const pt = bellButton.mapToItem(null, bellButton.width / 2, bellButton.height / 2);
            NotificationService.bellAnchorX = pt.x;
            NotificationService.bellAnchorY = Theme.barTopMargin + pt.y;
        }

        Component.onCompleted: Qt.callLater(syncCenterAnchors)
        onXChanged: syncCenterAnchors()
        onWidthChanged: syncCenterAnchors()

        Rectangle {
            id: centerBlock
            anchors.centerIn: parent
            height: Theme.barModuleHeight
            implicitWidth: centerRow.implicitWidth + (Theme.barModuleInnerPad * 2) + 3
            radius: Theme.radiusRailModule
            color: Theme.barModuleBg
            border.width: Theme.borderWidth
            border.color: Theme.railModuleBorder

            Behavior on color {
                ColorAnimation { duration: Theme.animPopoverIn; easing.type: Easing.OutCubic }
            }

            Row {
                id: centerRow
                anchors.centerIn: parent
                spacing: 4

                // Zone 1: Permanent Date + Clock + Weather -> WeatherPopover (centered under Island 2)
                Rectangle {
                    id: clockZone
                    readonly property bool isWeatherOpen: ControlCenterService.activePopover === "weather"

                    height: Theme.barControlHeight
                    implicitWidth: clockRow.implicitWidth + 14
                    radius: Theme.radiusRailControl
                    color: isWeatherOpen ? Theme.toneBarActiveBg : "transparent"
                    border.width: isWeatherOpen ? Theme.borderWidth : 0
                    border.color: Theme.barActiveBorder

                    StateOverlay {
                        hovered: clockMouse.containsMouse
                        pressed: clockMouse.pressed
                        activeSurface: clockZone.isWeatherOpen
                    }

                    Row {
                        id: clockRow
                        anchors.centerIn: parent
                        spacing: 0

                        UiText {
                            id: shortDateText
                            anchors.verticalCenter: parent.verticalCenter
                            rightPadding: 6
                            role: "title"
                            font.weight: Font.Normal
                            text: Strings.formatShortDate(systemClock.date) + " ·"
                            color: clockZone.isWeatherOpen ? Theme.textOnActiveMuted : Theme.textSecondary
                        }

                        UiText {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "title"
                            tabular: true
                            font.weight: Font.DemiBold
                            text: Strings.formatTime(systemClock.date, SettingsService.clock24h)
                            color: clockZone.isWeatherOpen ? Theme.barTextOnActive : Theme.barTextPrimary
                        }

                        Row {
                            visible: WeatherService.hasData
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 0

                            UiText {
                                anchors.verticalCenter: parent.verticalCenter
                                leftPadding: 6
                                rightPadding: 6
                                role: "title"
                                text: "·"
                                color: clockZone.isWeatherOpen ? Theme.textOnActiveMuted : Theme.textMuted
                            }

                            WeatherIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                condition: WeatherService.conditionKey
                                iconSize: 16
                                subtle: true
                                backdropColor: clockZone.isWeatherOpen ? Theme.toneBarSurfaceActive : Theme.barModuleBg
                                animated: Theme.motionLevel !== "off"
                                    && (clockZone.isWeatherOpen || clockMouse.containsMouse)
                            }

                            Item { width: 4; height: 1 }

                            UiText {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "title"
                                font.weight: Font.Medium
                                tabular: true
                                text: WeatherService.displayTemperature + "°"
                                color: clockZone.isWeatherOpen ? Theme.barTextOnActive : Theme.barTextPrimary
                            }
                        }
                    }

                    MouseArea {
                        id: clockMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ControlCenterService.togglePopoverAt("weather", clockMouse, barWindow.screen)
                    }
                }

                // Smooth lateral-expanding Dynamic Media Pill (Coral equalizer + seamless marquee; 0% idle CPU)
                Item {
                    id: mediaSlot
                    readonly property bool active: MprisService.hasPlayer && MprisService.displayTitle.length > 0
                    readonly property bool isMediaOpen: ControlCenterService.activePopover === "media"
                    readonly property real targetW: mediaInnerRow.implicitWidth
                    anchors.verticalCenter: parent.verticalCenter
                    height: Theme.barControlHeight
                    width: active ? targetW : 0
                    opacity: active ? 1.0 : 0.0
                    visible: width > 0.5 || active
                    clip: true

                    Behavior on width {
                        enabled: Theme.motionEnabled
                        NumberAnimation {
                            duration: Math.round(200 * Theme.motionScale)
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on opacity {
                        enabled: Theme.motionEnabled
                        NumberAnimation {
                            duration: Math.round(150 * Theme.motionScale)
                            easing.type: Easing.OutCubic
                        }
                    }

                    Row {
                        id: mediaInnerRow
                        anchors.centerIn: parent
                        spacing: 6

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1
                            height: 12
                            color: Theme.borderHairline
                        }

                        Rectangle {
                            id: mediaPill
                            anchors.verticalCenter: parent.verticalCenter
                            height: Theme.barControlHeight
                            implicitWidth: mediaPillRow.implicitWidth + 14
                            radius: Theme.radiusRailControl
                            color: mediaSlot.isMediaOpen ? Theme.accentSubtle : "transparent"
                            border.width: mediaSlot.isMediaOpen ? Theme.borderWidth : 0
                            border.color: Theme.accentBorder

                            StateOverlay {
                                hovered: mediaPillMouse.containsMouse
                                pressed: mediaPillMouse.pressed
                                activeSurface: mediaSlot.isMediaOpen
                            }

                            transformOrigin: Item.Center
                            scale: mediaPillMouse.pressed ? Theme.pressScaleButton : 1.0
                            Behavior on scale {
                                NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                            }

                            Row {
                                id: mediaPillRow
                                anchors.centerIn: parent
                                spacing: 6

                                // 4-bar Coral equalizer (moves ONLY while actively playing). Stepped at ~8 fps
                                // instead of a smooth 144 fps animation: every bar frame makes the compositor
                                // redraw and re-blur the bar on both monitors (~40% of a CPU core measured)
                                Row {
                                    id: eqRow
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1.5
                                    height: 12
                                    property int tick: 0

                                    Timer {
                                        interval: 125
                                        repeat: true
                                        running: mediaSlot.active && MprisService.isPlaying && Theme.motionEnabled && !LockService.locked
                                        onTriggered: eqRow.tick++
                                    }

                                    Repeater {
                                        model: [
                                            { minH: 3, maxH: 10, dur: 640 },
                                            { minH: 4, maxH: 12, dur: 490 },
                                            { minH: 3, maxH: 11, dur: 730 },
                                            { minH: 3, maxH: 9,  dur: 560 }
                                        ]

                                        delegate: Rectangle {
                                            required property var modelData
                                            required property int index
                                            width: 2
                                            radius: 1
                                            anchors.bottom: parent.bottom
                                            color: Theme.accent
                                            opacity: MprisService.isPlaying ? 1.0 : 0.55
                                            // Each bar follows its own sine at its own period (dur = half a cycle)
                                            height: MprisService.isPlaying
                                                ? Math.round(modelData.minH + (modelData.maxH - modelData.minH)
                                                    * (0.5 + 0.5 * Math.sin(eqRow.tick * 125 * Math.PI / modelData.dur + index)))
                                                : 3.5
                                        }
                                    }
                                }

                                // Seamless scrolling marquee (only scrolls when title exceeds 124px AND is playing)
                                Item {
                                    id: marqueeViewport
                                    anchors.verticalCenter: parent.verticalCenter
                                    readonly property int maxW: 124
                                    readonly property int gapPx: 28
                                    readonly property real textW: Math.ceil(marqueeLead.implicitWidth)
                                    readonly property bool shouldScroll: mediaSlot.active
                                        && MprisService.isPlaying
                                        && Theme.motionEnabled
                                        && !LockService.locked
                                        && textW > maxW
                                    width: Math.min(maxW, Math.max(24, textW))
                                    height: marqueeLead.implicitHeight
                                    clip: true

                                    Row {
                                        id: marqueeTrack
                                        spacing: marqueeViewport.gapPx
                                        property real scrollX: 0
                                        transform: Translate { x: marqueeTrack.scrollX }

                                        Connections {
                                            target: MprisService
                                            function onDisplayTitleChanged() {
                                                marqueeTrack.scrollX = 0;
                                                if (marqueeViewport.shouldScroll) {
                                                    marqueeAnim.restart();
                                                }
                                            }
                                        }

                                        // Scrolls one pass when the track changes and while the pill is hovered,
                                        // not forever: each scrolled frame redraws and re-blurs the bar
                                        Connections {
                                            target: mediaPillMouse
                                            function onContainsMouseChanged() {
                                                if (mediaPillMouse.containsMouse && marqueeViewport.shouldScroll && !marqueeAnim.running) {
                                                    marqueeAnim.start();
                                                }
                                            }
                                        }

                                        SequentialAnimation {
                                            id: marqueeAnim
                                            running: marqueeViewport.shouldScroll
                                            loops: 1
                                            onFinished: {
                                                if (mediaPillMouse.containsMouse && marqueeViewport.shouldScroll) {
                                                    marqueeAnim.start();
                                                }
                                            }
                                            onRunningChanged: {
                                                if (!running) {
                                                    marqueeTrack.scrollX = 0;
                                                }
                                            }
                                            PauseAnimation { duration: 2000 }
                                            NumberAnimation {
                                                target: marqueeTrack
                                                property: "scrollX"
                                                from: 0
                                                to: -(marqueeViewport.textW + marqueeViewport.gapPx)
                                                duration: Math.max(2800, Math.round((marqueeViewport.textW + marqueeViewport.gapPx) * 40))
                                                easing.type: Easing.Linear
                                            }
                                        }

                                        UiText {
                                            id: marqueeLead
                                            role: "caption"
                                            font.weight: Font.Medium
                                            renderType: marqueeViewport.shouldScroll ? Text.QtRendering : Theme.fontRenderType
                                            text: MprisService.displayTitle
                                            color: mediaSlot.isMediaOpen ? Theme.accent : Theme.barTextPrimary
                                        }

                                        UiText {
                                            visible: marqueeViewport.shouldScroll
                                            role: "caption"
                                            font.weight: Font.Medium
                                            renderType: Text.QtRendering
                                            text: MprisService.displayTitle
                                            color: mediaSlot.isMediaOpen ? Theme.accent : Theme.barTextPrimary
                                        }
                                    }

                                    // Subtle edge fades so marquee glyphs dissolve smoothly instead of hard-clipping
                                    readonly property color fadeEdgeColor: mediaSlot.isMediaOpen
                                        ? Qt.tint(Theme.barModuleBg, Theme.accentSubtle)
                                        : Theme.barModuleBg

                                    Rectangle {
                                        visible: marqueeTrack.scrollX < -1
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: 6
                                        z: 2
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: marqueeViewport.fadeEdgeColor }
                                            GradientStop { position: 1.0; color: "transparent" }
                                        }
                                    }

                                    Rectangle {
                                        visible: marqueeViewport.textW > marqueeViewport.maxW
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: 8
                                        z: 2
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: "transparent" }
                                            GradientStop { position: 1.0; color: marqueeViewport.fadeEdgeColor }
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: mediaPillMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ControlCenterService.togglePopoverAt("media", mediaPillMouse, barWindow.screen)
                            }
                        }
                    }
                }

                // Smooth lateral-expanding capture countdown pill inside Central Island (0% idle CPU when inactive)
                Item {
                    id: countdownSlot
                    readonly property bool active: CaptureService.countdownRemaining > 0
                    readonly property real targetW: cdInnerRow.implicitWidth
                    anchors.verticalCenter: parent.verticalCenter
                    height: Theme.barControlHeight
                    width: active ? targetW : 0
                    opacity: active ? 1.0 : 0.0
                    visible: width > 0.5 || active
                    clip: true

                    Behavior on width {
                        enabled: Theme.motionEnabled
                        NumberAnimation {
                            duration: Math.round(190 * Theme.motionScale)
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on opacity {
                        enabled: Theme.motionEnabled
                        NumberAnimation {
                            duration: Math.round(140 * Theme.motionScale)
                            easing.type: Easing.OutCubic
                        }
                    }

                    Row {
                        id: cdInnerRow
                        anchors.centerIn: parent
                        spacing: 6

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1
                            height: 12
                            color: Theme.borderHairline
                        }

                        Rectangle {
                            id: countdownPill
                            anchors.verticalCenter: parent.verticalCenter
                            height: Theme.barControlHeight
                            implicitWidth: cdPillRow.implicitWidth + 14
                            radius: Theme.radiusRailControl
                            color: Theme.accentSubtle
                            border.width: Theme.borderWidth
                            border.color: Theme.accentBorder

                            Row {
                                id: cdPillRow
                                anchors.centerIn: parent
                                spacing: 5

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "crop"
                                    size: 12
                                    color: Theme.accent

                                    SequentialAnimation on opacity {
                                        running: countdownSlot.active && Theme.motionEnabled
                                        loops: Animation.Infinite
                                        NumberAnimation { from: 1.0; to: 0.45; duration: 480; easing.type: Easing.InOutSine }
                                        NumberAnimation { from: 0.45; to: 1.0; duration: 480; easing.type: Easing.InOutSine }
                                    }
                                }

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "body"
                                    tabular: true
                                    font.weight: Font.DemiBold
                                    text: CaptureService.countdownRemaining > 0 ? (CaptureService.countdownRemaining + " s") : "0 s"
                                    color: Theme.accent
                                }
                            }
                        }
                    }
                }

                // Conditional active screen recording pill (visible strictly while recording, 0% idle CPU)
                Rectangle {
                    visible: RecorderService.recording
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 12
                    color: Theme.borderHairline
                }

                Rectangle {
                    id: recordPill
                    visible: RecorderService.recording
                    anchors.verticalCenter: parent.verticalCenter
                    height: Theme.barControlHeight
                    implicitWidth: recPillRow.implicitWidth + 14
                    radius: Theme.radiusRailControl
                    color: Theme.dangerSubtle
                    border.width: Theme.borderWidth
                    border.color: Theme.dangerBorder

                    StateOverlay {
                        hovered: recPillMouse.containsMouse
                        pressed: recPillMouse.pressed
                        tintColor: Theme.danger
                    }

                    Row {
                        id: recPillRow
                        anchors.centerIn: parent
                        spacing: 6

                        Rectangle {
                            id: recDot
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6
                            height: 6
                            radius: 3
                            color: Theme.danger

                            SequentialAnimation on opacity {
                                running: RecorderService.recording && Theme.motionLevel !== "off" && !LockService.locked
                                loops: Animation.Infinite
                                NumberAnimation { from: 1.0; to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                                NumberAnimation { from: 0.35; to: 1.0; duration: 700; easing.type: Easing.InOutSine }
                            }
                        }

                        UiText {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "body"
                            tabular: true
                            font.weight: Font.DemiBold
                            text: RecorderService.formatElapsed(RecorderService.elapsedSeconds)
                            color: Theme.danger
                        }
                    }

                    MouseArea {
                        id: recPillMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: RecorderService.stop()
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 12
                    color: Theme.borderHairline
                }

                // Zone 2: Animated Notification Bell (hover pendulum + 12s unread reminder + ripple + badge)
                Rectangle {
                    id: bellButton
                    readonly property bool isNotifOpen: ControlCenterService.activePopover === "notifications"
                    readonly property int unread: NotificationService.unreadCount

                    width: unread > 0 ? 31 : 25
                    height: Theme.barControlHeight
                    radius: Theme.radiusRailControl
                    color: isNotifOpen ? Theme.accentSubtle : "transparent"
                    border.width: isNotifOpen ? Theme.borderWidth : 0
                    border.color: Theme.accentBorder

                    onXChanged: centerIsland.syncCenterAnchors()
                    onWidthChanged: centerIsland.syncCenterAnchors()

                    StateOverlay {
                        hovered: bellMouse.containsMouse
                        pressed: bellMouse.pressed
                        activeSurface: bellButton.isNotifOpen
                    }

                    transformOrigin: Item.Center
                    scale: bellMouse.pressed ? Theme.pressScaleButton : 1.0
                    Behavior on scale {
                        NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                    }

                    // Concentric Coral ping ring (on toast archive & periodic unread reminder)
                    Rectangle {
                        id: bellRipple
                        anchors.centerIn: parent
                        width: 12
                        height: 12
                        radius: width / 2
                        color: "transparent"
                        border.width: 1.5
                        border.color: Theme.accent
                        opacity: 0.0
                        visible: opacity > 0.01

                        ParallelAnimation {
                            id: rippleAnim
                            NumberAnimation {
                                target: bellRipple; property: "width"
                                from: 12; to: 32; duration: Theme.motionEnabled ? Math.round(340 * Theme.motionScale) : 0
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                target: bellRipple; property: "height"
                                from: 12; to: 32; duration: Theme.motionEnabled ? Math.round(340 * Theme.motionScale) : 0
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                target: bellRipple; property: "opacity"
                                from: 0.78; to: 0.0; duration: Theme.motionEnabled ? Math.round(340 * Theme.motionScale) : 0
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Icon {
                        id: bellIcon
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: bellButton.unread > 0 ? -4 : 0
                        name: "bell"
                        size: 16
                        color: bellButton.isNotifOpen ? Theme.accent : Theme.barTextPrimary
                        transformOrigin: Item.Top

                        SequentialAnimation {
                            id: hoverSwingAnim
                            NumberAnimation { target: bellIcon; property: "rotation"; to: 14; duration: 70; easing.type: Easing.InOutSine }
                            NumberAnimation { target: bellIcon; property: "rotation"; to: -11; duration: 75; easing.type: Easing.InOutSine }
                            NumberAnimation { target: bellIcon; property: "rotation"; to: 6; duration: 75; easing.type: Easing.InOutSine }
                            NumberAnimation { target: bellIcon; property: "rotation"; to: -3; duration: 70; easing.type: Easing.InOutSine }
                            NumberAnimation { target: bellIcon; property: "rotation"; to: 0; duration: 70; easing.type: Easing.InOutSine }
                        }

                        SequentialAnimation {
                            id: reminderSwingAnim
                            NumberAnimation { target: bellIcon; property: "rotation"; to: 12; duration: 75; easing.type: Easing.InOutSine }
                            NumberAnimation { target: bellIcon; property: "rotation"; to: -10; duration: 80; easing.type: Easing.InOutSine }
                            NumberAnimation { target: bellIcon; property: "rotation"; to: 7; duration: 75; easing.type: Easing.InOutSine }
                            NumberAnimation { target: bellIcon; property: "rotation"; to: -4; duration: 70; easing.type: Easing.InOutSine }
                            NumberAnimation { target: bellIcon; property: "rotation"; to: 0; duration: 65; easing.type: Easing.InOutSine }
                        }

                        SequentialAnimation {
                            id: absorbSwingAnim
                            NumberAnimation { target: bellIcon; property: "rotation"; to: 10; duration: 65; easing.type: Easing.InOutSine }
                            NumberAnimation { target: bellIcon; property: "rotation"; to: -7; duration: 75; easing.type: Easing.InOutSine }
                            NumberAnimation { target: bellIcon; property: "rotation"; to: 0; duration: 70; easing.type: Easing.InOutSine }
                        }
                    }

                    Rectangle {
                        id: bellBadge
                        visible: bellButton.unread > 0
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 2
                        anchors.rightMargin: 2
                        height: 12
                        width: Math.max(12, badgeTxt.implicitWidth + 5)
                        radius: 6
                        color: Theme.accent
                        transformOrigin: Item.Center

                        SequentialAnimation {
                            id: badgePopAnim
                            NumberAnimation { target: bellBadge; property: "scale"; from: 1.0; to: 1.24; duration: 85; easing.type: Easing.OutCubic }
                            NumberAnimation { target: bellBadge; property: "scale"; from: 1.24; to: 1.0; duration: 95; easing.type: Easing.OutCubic }
                        }

                        UiText {
                            id: badgeTxt
                            anchors.centerIn: parent
                            role: "micro"
                            font.pointSize: 9 * 0.75
                            font.weight: Font.Bold
                            tabular: true
                            text: bellButton.unread > 9 ? "9+" : String(bellButton.unread)
                            color: Theme.textOnAccent
                        }
                    }

                    // 15s unread reminder strictly running: false when unread === 0 (0.00% idle CPU)
                    Timer {
                        interval: 15000
                        repeat: true
                        running: bellButton.unread > 0 && Theme.motionLevel !== "off" && !bellButton.isNotifOpen && !LockService.locked
                        onTriggered: {
                            if (!hoverSwingAnim.running && !absorbSwingAnim.running) {
                                rippleAnim.restart();
                                reminderSwingAnim.restart();
                            }
                        }
                    }

                    Connections {
                        target: NotificationService
                        function onBellAbsorbed() {
                            if (Theme.motionEnabled) {
                                rippleAnim.restart();
                                hoverSwingAnim.stop();
                                reminderSwingAnim.stop();
                                absorbSwingAnim.restart();
                                badgePopAnim.restart();
                            }
                        }
                    }

                    MouseArea {
                        id: bellMouse
                        anchors.fill: parent
                        z: 5
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            if (Theme.motionEnabled && !hoverSwingAnim.running && !absorbSwingAnim.running) {
                                reminderSwingAnim.stop();
                                hoverSwingAnim.restart();
                            }
                        }
                        onClicked: ControlCenterService.togglePopoverAt("notifications", bellMouse, barWindow.screen)
                    }
                }
            }
        }
    }

    // ========================================================================
    // ISLAND 3 — RIGHT: Systray, Status (Green Dots), Theme Toggle & kj Menu
    // ========================================================================
    Rectangle {
        id: rightIsland
        anchors.right: parent.right
        anchors.rightMargin: Theme.barSideMargin
        anchors.top: parent.top
        height: Theme.barHeight
        width: Math.ceil(rightRow.implicitWidth + (Theme.barRailPadding * 2))
        radius: Theme.radiusRail
        color: Theme.barRailBg
        antialiasing: true

        CrispBorder {
            radius: Theme.radiusRail
            borderWidth: Theme.borderWidth
            borderColor: Theme.borderFrosted
            z: 20
        }

        Behavior on color {
            ColorAnimation { duration: Theme.animPopoverIn; easing.type: Easing.OutCubic }
        }

        function syncRightBounds() {
            ControlCenterService.rightIslandX = x;
            ControlCenterService.rightIslandW = width;
        }
        Component.onCompleted: Qt.callLater(syncRightBounds)
        onXChanged: syncRightBounds()
        onWidthChanged: syncRightBounds()

        Row {
            id: rightRow
            anchors.centerIn: parent
            spacing: Theme.bentoSpacing

            // System Monitor Capsule (compact live metrics OR icon-only 0% idle CPU -> opens SystemMonitorPopover)
            Rectangle {
                id: monitorBlock
                readonly property bool isOpen: ControlCenterService.activePopover === "monitor"
                readonly property bool showInline: SettingsService.showBarMetrics && SettingsService.anyBarMetric
                readonly property int activeTemp: SystemMonitorService.cpuTemp >= 0
                    ? SystemMonitorService.cpuTemp
                    : SystemMonitorService.gpuTemp
                readonly property color tempColor: activeTemp >= 85
                    ? Theme.danger
                    : (activeTemp >= 75 ? Theme.warning : (isOpen ? Theme.accent : Theme.barTextPrimary))

                height: Theme.barModuleHeight
                implicitWidth: monitorBtn.implicitWidth + 6
                radius: Theme.radiusRailModule
                color: Theme.barModuleBg
                border.width: Theme.borderWidth
                border.color: Theme.railModuleBorder

                Behavior on color {
                    ColorAnimation { duration: Theme.animPopoverIn; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    id: monitorBtn
                    anchors.centerIn: parent
                    height: Theme.barControlHeight
                    implicitWidth: monitorBlock.showInline
                        ? (Math.ceil(monitorMetricsRow.implicitWidth) + 12)
                        : 24
                    radius: Theme.radiusRailControl
                    color: "transparent"
                    border.width: (monitorBlock.isOpen || monitorMouse.containsMouse) ? Theme.borderWidth : 0
                    border.color: monitorBlock.isOpen ? Theme.accentBorder : Theme.borderHairline

                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: Theme.accentSubtle
                        opacity: monitorBlock.isOpen ? 1.0 : 0.0
                        Behavior on opacity {
                            NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                        }
                    }

                    StateOverlay {
                        hovered: monitorMouse.containsMouse
                        pressed: monitorMouse.pressed
                        activeSurface: monitorBlock.isOpen
                    }

                    // Avoid scaling wide NativeRendering metric text on press (prevents glyph/icon subpixel jitter)
                    transformOrigin: Item.Center
                    scale: (!monitorBlock.showInline && monitorMouse.pressed) ? Theme.pressScaleButton : 1.0
                    Behavior on scale {
                        NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                    }

                    // Icon-only fallback when inline metrics are turned off (0% idle CPU)
                    Icon {
                        visible: !monitorBlock.showInline
                        anchors.centerIn: parent
                        name: "activity"
                        size: 14
                        color: monitorBlock.isOpen ? Theme.accent : Theme.barTextPrimary
                    }

                    // Compact live inline metrics (CPU + Temp + RAM + Net) anchored on exact integer pixels
                    Row {
                        id: monitorMetricsRow
                        visible: monitorBlock.showInline
                        x: Math.round((parent.width - implicitWidth) / 2)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        // CPU
                        Row {
                            visible: SettingsService.barMetricCpu
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "cpu"
                                size: 13
                                color: Theme.accent
                            }

                            UiText {
                                id: cpuValText
                                anchors.verticalCenter: parent.verticalCenter
                                role: "caption"
                                tabular: true
                                font.weight: Font.Medium
                                text: SystemMonitorService.hasData ? (SystemMonitorService.cpuPct + "%") : "--"
                                color: monitorBlock.isOpen ? Theme.accent : Theme.barTextPrimary
                            }
                        }

                        // Temperature (CPU / GPU)
                        Row {
                            visible: SettingsService.barMetricTemp && monitorBlock.activeTemp >= 0
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "thermometer"
                                size: 13
                                color: monitorBlock.activeTemp >= 75 ? monitorBlock.tempColor : Theme.accent
                            }

                            UiText {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "caption"
                                tabular: true
                                font.weight: Font.Medium
                                text: monitorBlock.activeTemp + "°"
                                color: monitorBlock.tempColor
                            }
                        }

                        // RAM
                        Row {
                            visible: SettingsService.barMetricRam
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "memory-stick"
                                size: 13
                                color: Theme.accent
                            }

                            UiText {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "caption"
                                tabular: true
                                font.weight: Font.Medium
                                text: SystemMonitorService.hasData
                                    ? (SystemMonitorService.ramUsedGib.toFixed(1) + "G")
                                    : "--"
                                color: monitorBlock.isOpen ? Theme.accent : Theme.barTextPrimary
                            }
                        }

                        // Network download speed
                        Row {
                            visible: SettingsService.barMetricNet && SystemMonitorService.hasData && SystemMonitorService.netIface.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3

                            UiText {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "caption"
                                font.weight: Font.DemiBold
                                text: "↓"
                                color: Theme.accent
                            }

                            UiText {
                                id: netValText
                                anchors.verticalCenter: parent.verticalCenter
                                role: "caption"
                                tabular: true
                                font.weight: Font.Medium
                                text: SystemMonitorService.formatSpeed(SystemMonitorService.netDownBps, true)
                                color: monitorBlock.isOpen ? Theme.accent : Theme.barTextPrimary
                            }
                        }

                        // Laptop battery indicator (hidden with 0px cost on desktops)
                        Row {
                            visible: SettingsService.barMetricBattery && SystemMonitorService.hasData && SystemMonitorService.batteryPresent
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: SystemMonitorService.batteryIconName
                                size: 13
                                color: SystemMonitorService.batteryCharging
                                    ? Theme.success
                                    : (SystemMonitorService.batteryCritical
                                        ? Theme.danger
                                        : (SystemMonitorService.batteryLow ? Theme.warning : Theme.accent))
                            }

                            UiText {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "caption"
                                tabular: true
                                font.weight: Font.Medium
                                text: SystemMonitorService.batteryPercent + "%"
                                color: SystemMonitorService.batteryCritical
                                    ? Theme.danger
                                    : (monitorBlock.isOpen ? Theme.accent : Theme.barTextPrimary)
                            }
                        }
                    }

                    MouseArea {
                        id: monitorMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ControlCenterService.togglePopoverAt("monitor", monitorMouse, barWindow.screen)
                    }
                }
            }

            // Quick Utilities Capsule ([ folder  settings  theme ]) — grouped with airy padding
            Rectangle {
                id: quickAppsBlock
                height: Theme.barModuleHeight
                implicitWidth: quickAppsRow.implicitWidth + 8
                radius: Theme.radiusRailModule
                color: Theme.barModuleBg
                border.width: Theme.borderWidth
                border.color: Theme.railModuleBorder

                Behavior on color {
                    ColorAnimation { duration: Theme.animPopoverIn; easing.type: Easing.OutCubic }
                }

                Row {
                    id: quickAppsRow
                    anchors.centerIn: parent
                    spacing: 4

                    // Direct Files button (Super+E)
                    Rectangle {
                        id: filesQuickBtn
                        readonly property bool isActive: FilesService.open || FilesService.extraWindows.count > 0

                        anchors.verticalCenter: parent.verticalCenter
                        height: Theme.barControlHeight
                        width: 24
                        radius: Theme.radiusRailControl
                        color: isActive ? Theme.accentSubtle : "transparent"
                        border.width: (isActive || filesQuickMouse.containsMouse) ? Theme.borderWidth : 0
                        border.color: isActive ? Theme.accentBorder : Theme.borderHairline

                        Behavior on border.color {
                            ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                        }

                        StateOverlay {
                            hovered: filesQuickMouse.containsMouse
                            pressed: filesQuickMouse.pressed
                            activeSurface: filesQuickBtn.isActive
                        }

                        transformOrigin: Item.Center
                        scale: filesQuickMouse.pressed ? Theme.pressScaleButton : 1.0
                        Behavior on scale {
                            NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                        }

                        Icon {
                            anchors.centerIn: parent
                            name: "folder"
                            size: 15
                            color: filesQuickBtn.isActive ? Theme.accent : Theme.barTextPrimary
                        }

                        MouseArea {
                            id: filesQuickMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            // Opens Files, or another window when one is already open
                            onClicked: {
                                ControlCenterService.hide();
                                FilesService.newWindow("");
                            }
                        }
                    }

                    // Direct Settings button
                    Rectangle {
                        id: settingsQuickBtn
                        readonly property bool isActive: ControlCenterService.settingsOpen

                        anchors.verticalCenter: parent.verticalCenter
                        height: Theme.barControlHeight
                        width: 24
                        radius: Theme.radiusRailControl
                        color: isActive ? Theme.accentSubtle : "transparent"
                        border.width: (isActive || settingsQuickMouse.containsMouse) ? Theme.borderWidth : 0
                        border.color: isActive ? Theme.accentBorder : Theme.borderHairline

                        Behavior on border.color {
                            ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                        }

                        StateOverlay {
                            hovered: settingsQuickMouse.containsMouse
                            pressed: settingsQuickMouse.pressed
                            activeSurface: settingsQuickBtn.isActive
                        }

                        transformOrigin: Item.Center
                        scale: settingsQuickMouse.pressed ? Theme.pressScaleButton : 1.0
                        Behavior on scale {
                            NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                        }

                        Icon {
                            anchors.centerIn: parent
                            name: "settings"
                            size: 15
                            color: settingsQuickBtn.isActive ? Theme.accent : Theme.barTextPrimary
                        }

                        MouseArea {
                            id: settingsQuickMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ControlCenterService.toggleSettings("")
                        }
                    }

                    // Safe Shell + Umbriel reload button
                    Rectangle {
                        id: reloadQuickBtn
                        property bool reloading: false

                        anchors.verticalCenter: parent.verticalCenter
                        height: Theme.barControlHeight
                        width: 24
                        radius: Theme.radiusRailControl
                        color: "transparent"
                        border.width: (reloading || reloadQuickMouse.containsMouse) ? Theme.borderWidth : 0
                        border.color: Theme.accentBorder

                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: Theme.accentSubtle
                            opacity: (reloadQuickBtn.reloading || reloadQuickMouse.containsMouse) ? 1.0 : 0.0
                            Behavior on opacity {
                                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                            }
                        }

                        StateOverlay {
                            hovered: reloadQuickMouse.containsMouse
                            pressed: reloadQuickMouse.pressed
                            activeSurface: reloadQuickBtn.reloading
                        }

                        transformOrigin: Item.Center
                        scale: reloadQuickMouse.pressed ? Theme.pressScaleButton : 1.0
                        Behavior on scale {
                            NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                        }

                        Icon {
                            id: reloadQuickIcon
                            anchors.centerIn: parent
                            name: "refresh-cw"
                            size: 14
                            color: (reloadQuickBtn.reloading || reloadQuickMouse.containsMouse) ? Theme.accent : Theme.barTextPrimary

                            RotationAnimation on rotation {
                                from: 0
                                to: 360
                                duration: 700
                                loops: Animation.Infinite
                                running: reloadQuickBtn.reloading && Theme.motionEnabled
                            }
                        }

                        MouseArea {
                            id: reloadQuickMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !reloadQuickBtn.reloading
                            cursorShape: reloadQuickBtn.reloading ? Qt.ArrowCursor : Qt.PointingHandCursor
                            onClicked: {
                                reloadQuickBtn.reloading = true;
                                ControlCenterService.hide();
                                LauncherService.hide();
                                CaptureService.close();
                                Quickshell.execDetached([
                                    SettingsService.helperPath,
                                    "reload-shell",
                                    SettingsService.umbrielConfigPath
                                ]);
                            }
                        }
                    }

                    // Inline Theme Switcher (Light / Dark) grouped in the same capsule
                    ThemeTogglerButton {
                        anchors.verticalCenter: parent.verticalCenter
                        compactInline: true
                    }
                }
            }

            // SystemTray + Status Module ([ Tray │ 🔊 25% 🖧● ᛒ● ])
            Rectangle {
                id: systemBlock
                height: Theme.barModuleHeight
                implicitWidth: systemBlockRow.implicitWidth + (Theme.barModuleInnerPad * 2)
                radius: Theme.radiusRailModule
                color: Theme.barModuleBg
                border.width: Theme.borderWidth
                border.color: Theme.railModuleBorder

                Behavior on color {
                    ColorAnimation { duration: Theme.animPopoverIn; easing.type: Easing.OutCubic }
                }

                Row {
                    id: systemBlockRow
                    anchors.centerIn: parent
                    spacing: 6

                    // Conditional SystemTray (0px + hidden divider when empty)
                    Row {
                        id: trayRow
                        visible: barWindow.trayItems.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Repeater {
                            model: barWindow.visibleTrayItems

                            delegate: Rectangle {
                                id: trayButton
                                required property var modelData

                                width: Theme.barControlHeight
                                height: Theme.barControlHeight
                                radius: Theme.radiusRailControl
                                color: "transparent"

                                StateOverlay {
                                    hovered: trayMouseArea.containsMouse
                                    pressed: trayMouseArea.pressed
                                }

                                transformOrigin: Item.Center
                                scale: trayMouseArea.pressed ? Theme.pressScaleButton : 1.0
                                Behavior on scale {
                                    NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                                }

                                Image {
                                    anchors.centerIn: parent
                                    width: 14
                                    height: 14
                                    source: trayButton.modelData ? trayButton.modelData.icon : ""
                                    sourceSize: Qt.size(Math.round(14 * barWindow.dpr), Math.round(14 * barWindow.dpr))
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    mipmap: false
                                }

                                MouseArea {
                                    id: trayMouseArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: function(mouse) {
                                        const item = trayButton.modelData;
                                        if (!item) {
                                            ControlCenterService.hide();
                                            return;
                                        }
                                        // Left click opens the menu when there is one (as Ubuntu's AppIndicator support does):
                                        // Ayatana indicators (update-notifier) have no Activate, and apps such as
                                        // ZapFast only show their window from the menu
                                        if ((mouse.button !== Qt.MiddleButton || item.onlyMenu) && item.hasMenu) {
                                            const pos = trayButton.mapToItem(null, trayButton.width / 2, trayButton.height);
                                            ControlCenterService.openTrayMenu(item, pos.x, barWindow.screen);
                                        } else {
                                            ControlCenterService.hide();
                                            // Middle click (or a click on an item without a menu) activates the app
                                            item.activate();
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            visible: barWindow.overflowTrayItems.length > 0
                            width: Theme.barControlHeight
                            height: Theme.barControlHeight
                            radius: Theme.radiusRailControl
                            color: ControlCenterService.trayOverflowOpen ? Theme.toneBarSurfaceActive : "transparent"

                            StateOverlay {
                                hovered: overflowMouse.containsMouse
                                pressed: overflowMouse.pressed
                                activeSurface: ControlCenterService.trayOverflowOpen
                            }

                            transformOrigin: Item.Center
                            scale: overflowMouse.pressed ? Theme.pressScaleButton : 1.0
                            Behavior on scale {
                                NumberAnimation { duration: Theme.animPress; easing.type: Easing.OutCubic }
                            }

                            Icon {
                                anchors.centerIn: parent
                                name: "chevron-right"
                                size: 14
                                rotation: ControlCenterService.trayOverflowOpen ? 270 : 90
                                color: ControlCenterService.trayOverflowOpen ? Theme.barTextOnActive : Theme.textSecondary

                                Behavior on rotation {
                                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                                }
                            }

                            MouseArea {
                                id: overflowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ControlCenterService.toggleTrayOverflow(barWindow.screen,
                                    overflowMouse.mapToItem(null, overflowMouse.width / 2, 0).x)
                            }
                        }
                    }

                    Rectangle {
                        visible: barWindow.trayItems.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1
                        height: 12
                        color: Theme.borderHairline
                    }

                    // Status zone: Volume + Connections globe (network, Wi-Fi, Bluetooth; side green dot) -> ControlCenterPopover
                    Rectangle {
                        id: statusPill
                        readonly property bool isHubOpen: ControlCenterService.activePopover === "control"
                        readonly property color statusDotColor: Theme.success

                        height: Theme.barControlHeight
                        implicitWidth: statusRow.implicitWidth + 14
                        radius: Theme.radiusRailControl
                        color: isHubOpen ? Theme.toneBarActiveBg : "transparent"
                        border.width: isHubOpen ? Theme.borderWidth : 0
                        border.color: Theme.barActiveBorder

                        StateOverlay {
                            hovered: statusMouse.containsMouse
                            pressed: statusMouse.pressed
                            activeSurface: statusPill.isHubOpen
                        }

                        Row {
                            id: statusRow
                            x: Math.round((parent.width - width) / 2)
                            y: Math.round((parent.height - height) / 2)
                            spacing: 10

                            // Microphone in use: mic glyph + 6px danger dot, only while an app records
                            // from a microphone (PipeWire stream bindings; zero cost when idle)
                            Row {
                                id: micRow
                                // Hovering the mic names the apps using it (the pill's MouseArea covers it, so hover is read from there)
                                readonly property bool hovered: visible && statusMouse.containsMouse
                                    && statusMouse.mouseX >= statusRow.x + x - 4
                                    && statusMouse.mouseX <= statusRow.x + x + width + 4
                                visible: AudioService.micInUse
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3

                                LazyLoader {
                                    active: micRow.hovered && !statusPill.isHubOpen

                                    PopupWindow {
                                        id: micTip
                                        visible: true
                                        // Click-through: a hint, never a target
                                        mask: Region {}
                                        anchor.item: micRow
                                        // Centered under the mic, but kept inside the screen like the other menus
                                        // Re-read whenever the bar re-lays out (the pill shifts as the mic icon appears)
                                        readonly property real micLeft: micRow.x + statusRow.x + statusPill.x + statusPill.width
                                            + barWindow.width > -1e9 ? micRow.mapToItem(null, 0, 0).x : 0
                                        anchor.rect.x: Math.round(Math.max(Theme.barSideMargin,
                                            Math.min(barWindow.width - Theme.barSideMargin - micTip.implicitWidth,
                                                micLeft + (micRow.width - micTip.implicitWidth) / 2)) - micLeft)
                                        // Same height as the other bar menus (their card starts at popoverTopOffset)
                                        anchor.rect.y: Theme.popoverTopOffset - 8 - Theme.barTopMargin
                                            - Math.round(micRow.mapToItem(null, 0, 0).y)
                                        anchor.rect.width: 1
                                        anchor.rect.height: 1
                                        // As wide as its longest line (card + row paddings + icon), centered under the mic
                                        implicitWidth: Math.round(Math.max(150, Math.min(260,
                                            Math.max(micTipMeasure.implicitWidth + 22, micTipTitleMeasure.implicitWidth)
                                            + 16 + 10 + Theme.bentoPadding * 2)))
                                        implicitHeight: micCard.implicitHeight + (Theme.bentoPadding * 2) + 8
                                        color: "transparent"

                                        // Unconstrained copies of the texts, only to size the card
                                        Column {
                                            id: micTipMeasure
                                            visible: false
                                            Repeater {
                                                model: AudioService.micUsers
                                                delegate: UiText {
                                                    required property string modelData
                                                    role: "body"
                                                    text: modelData
                                                }
                                            }
                                        }

                                        UiText {
                                            id: micTipTitleMeasure
                                            visible: false
                                            role: "caption"
                                            font.weight: Font.DemiBold
                                            text: AudioService.micMuted ? Strings.barMicInUseMuted : Strings.barMicInUse
                                        }

                                        // Same card, header and rows as the bar's other menus
                                        SurfaceCard {
                                            id: micCardSurface
                                            bento: true
                                            x: 0
                                            y: 8
                                            width: parent.width
                                            height: parent.height - 8

                                            property real animY: Theme.motionEnabled ? -8 : 0
                                            transform: Translate { y: micCardSurface.animY }
                                            opacity: Theme.motionEnabled ? Theme.animBlurOpacityFloor : 1.0

                                            Component.onCompleted: micEnter.start()

                                            ParallelAnimation {
                                                id: micEnter
                                                NumberAnimation {
                                                    target: micCardSurface; property: "animY"
                                                    from: Theme.motionEnabled ? -8 : 0; to: 0
                                                    duration: Theme.animPopoverIn
                                                    easing.type: Easing.OutCubic
                                                }
                                                NumberAnimation {
                                                    target: micCardSurface; property: "opacity"
                                                    from: Theme.motionEnabled ? Theme.animBlurOpacityFloor : 1.0; to: 1.0
                                                    duration: Theme.animOpacityIn
                                                    easing.type: Easing.OutCubic
                                                }
                                            }

                                            BentoCard {
                                                id: micCard
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.top: parent.top
                                                anchors.margins: Theme.bentoPadding
                                                pad: 5

                                                Column {
                                                    width: parent.width
                                                    spacing: 2

                                                    UiText {
                                                        width: parent.width
                                                        leftPadding: 8
                                                        rightPadding: 8
                                                        height: 24
                                                        verticalAlignment: Text.AlignVCenter
                                                        role: "caption"
                                                        font.weight: Font.DemiBold
                                                        text: AudioService.micMuted ? Strings.barMicInUseMuted : Strings.barMicInUse
                                                        color: Theme.textMuted
                                                        elide: Text.ElideRight
                                                    }

                                                    Rectangle {
                                                        width: parent.width - 12
                                                        anchors.horizontalCenter: parent.horizontalCenter
                                                        height: 1
                                                        color: Theme.borderHairline
                                                    }

                                                    Repeater {
                                                        model: AudioService.micUsers

                                                        delegate: Item {
                                                            id: micUserRow
                                                            required property string modelData
                                                            width: parent ? parent.width : 0
                                                            height: 30

                                                            Row {
                                                                anchors.fill: parent
                                                                anchors.leftMargin: 8
                                                                anchors.rightMargin: 8
                                                                spacing: 8

                                                                Icon {
                                                                    anchors.verticalCenter: parent.verticalCenter
                                                                    name: AudioService.micMuted ? "mic-off" : "mic"
                                                                    size: 14
                                                                    color: AudioService.micMuted ? Theme.textMuted : Theme.danger
                                                                }

                                                                UiText {
                                                                    anchors.verticalCenter: parent.verticalCenter
                                                                    width: parent.width - 22
                                                                    role: "body"
                                                                    text: micUserRow.modelData
                                                                    color: Theme.textPrimary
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

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: AudioService.micMuted ? "mic-off" : "mic"
                                    size: 16
                                    color: statusPill.isHubOpen
                                        ? Theme.barTextOnActive
                                        : (AudioService.micMuted ? Theme.textMuted : Theme.barTextPrimary)
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: AudioService.micMuted ? Theme.textMuted : Theme.danger
                                }
                            }

                            // Volume (icon only; the level shows in the control center and the OSD)
                            Row {
                                visible: AudioService.available
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: AudioService.muted
                                        ? "volume-x"
                                        : (AudioService.volumePercent < 40 ? "volume-1" : "volume-2")
                                    size: 16
                                    color: statusPill.isHubOpen
                                        ? Theme.barTextOnActive
                                        : (AudioService.muted ? Theme.textMuted : Theme.barTextPrimary)
                                }

                            }

                            // Network icon (crisp 16px, integer-aligned) + lateral 2x10 ceramic status micro-bar
                            Row {
                                visible: NetworkService.available
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: barWindow.networkIconName
                                    // The globe's circle fills its box; 13px matches the speaker icon's height
                                    size: 13
                                    color: statusPill.isHubOpen
                                        ? Theme.barTextOnActive
                                        : (barWindow.networkConnected ? Theme.barTextPrimary : Theme.textMuted)
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 2
                                    height: 10
                                    radius: 1
                                    color: barWindow.connectionsActive ? statusPill.statusDotColor : Theme.textMuted
                                    opacity: barWindow.connectionsActive ? 1.0 : 0.25
                                }
                            }

                            // Bluetooth icon: hidden from the bar; Bluetooth stays in the control center
                            Row {
                                visible: false
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: BluetoothService.powered ? "bluetooth" : "bluetooth-off"
                                    size: 16
                                    opacity: BluetoothService.powered ? 1.0 : 0.45
                                    color: statusPill.isHubOpen
                                        ? Theme.barTextOnActive
                                        : (BluetoothService.powered ? Theme.barTextPrimary : Theme.textMuted)
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 2
                                    height: 10
                                    radius: 1
                                    color: (BluetoothService.powered && BluetoothService.hasConnectedDevice)
                                        ? statusPill.statusDotColor
                                        : Theme.textMuted
                                    opacity: (BluetoothService.powered && BluetoothService.hasConnectedDevice) ? 1.0 : 0.25
                                }
                            }
                        }

                        MouseArea {
                            id: statusMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: function(mouse) {
                                if (mouse.button === Qt.MiddleButton) {
                                    AudioService.toggleMute(true);
                                } else {
                                    ControlCenterService.toggle("");
                                }
                            }
                            onWheel: function(wheel) {
                                if (wheel.angleDelta.y > 0) {
                                    AudioService.stepVolume(0.05);
                                } else if (wheel.angleDelta.y < 0) {
                                    AudioService.stepVolume(-0.05);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Lazy overflow popover for SystemTray items beyond the visible limit (aligned under Island 3)
    Loader {
        active: ControlCenterService.trayOverflowOpen
            && (!ControlCenterService.trayOverflowScreen || ControlCenterService.trayOverflowScreen === barWindow.screen)
            && barWindow.overflowTrayItems.length > 0
        sourceComponent: Component {
            PanelWindow {
                screen: barWindow.screen
                // Centered under the overflow button, kept inside the screen margins
                readonly property real _maxLeft: Math.max(Theme.barSideMargin, barWindow.width - implicitWidth - Theme.barSideMargin)
                anchors {
                    top: true
                    left: true
                }
                margins {
                    top: Theme.popoverTopOffset
                    left: ControlCenterService.trayOverflowAnchorX < 0
                        ? _maxLeft
                        : Math.round(Math.max(Theme.barSideMargin, Math.min(_maxLeft,
                            ControlCenterService.trayOverflowAnchorX - implicitWidth / 2)))
                }
                implicitWidth: overflowRow.implicitWidth + (Theme.bentoPadding * 2) + 12
                implicitHeight: 36 + (Theme.bentoPadding * 2)
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"

                WlrLayershell.namespace: "kj-popover"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: ControlCenterService.trayOverflowOpen
                    ? WlrKeyboardFocus.Exclusive
                    : WlrKeyboardFocus.None

                Item {
                    focus: true
                    Keys.onEscapePressed: ControlCenterService.trayOverflowOpen = false
                }

                SurfaceCard {
                    bento: true
                    anchors.fill: parent

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: Theme.bentoPadding
                        radius: Theme.bentoCardRadius
                        color: Theme.barModuleBg

                        Row {
                            id: overflowRow
                            anchors.centerIn: parent
                            spacing: 4

                            Repeater {
                                model: barWindow.overflowTrayItems

                                delegate: Rectangle {
                                    id: ovBtn
                                    required property var modelData
                                    width: 26
                                    height: 26
                                    radius: Theme.bentoRowRadius
                                    color: "transparent"

                                    StateOverlay {
                                        hovered: ovMouse.containsMouse
                                        pressed: ovMouse.pressed
                                    }

                                    Image {
                                        anchors.centerIn: parent
                                        width: 14
                                        height: 14
                                        source: ovBtn.modelData ? ovBtn.modelData.icon : ""
                                        sourceSize: Qt.size(Math.round(14 * barWindow.dpr), Math.round(14 * barWindow.dpr))
                                        fillMode: Image.PreserveAspectFit
                                        smooth: true
                                        mipmap: false
                                    }

                                    MouseArea {
                                        id: ovMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: function(mouse) {
                                            ControlCenterService.trayOverflowOpen = false;
                                            const item = ovBtn.modelData;
                                            if (!item) {
                                                return;
                                            }
                                            // Left click opens the menu when there is one (see the bar's tray above)
                                            if ((mouse.button !== Qt.MiddleButton || item.onlyMenu) && item.hasMenu) {
                                                const anchorX = barWindow.width - Theme.barSideMargin - 118;
                                                ControlCenterService.openTrayMenu(item, anchorX, barWindow.screen);
                                            } else {
                                                // Middle click (or a click on an item without a menu) activates the app
                                                item.activate();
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
