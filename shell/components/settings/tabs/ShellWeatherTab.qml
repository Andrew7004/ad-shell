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

    property var searchResults: []
    property bool searching: false
    property bool searchAttempted: false
    property var activeXhr: null

    function abortSearch() {
        geoTimeoutTimer.stop();
        if (activeXhr) {
            const stale = activeXhr;
            activeXhr = null;
            stale.onreadystatechange = null;
            try {
                stale.abort();
            } catch (err) {
                // Ignore abort errors
            }
        }
        searching = false;
    }

    function runCitySearch(rawQuery) {
        const q = (rawQuery || "").trim();
        abortSearch();
        if (q.length < 2) {
            searchResults = [];
            searchAttempted = false;
            return;
        }

        searching = true;
        searchAttempted = true;
        const url = "https://geocoding-api.open-meteo.com/v1/search?name="
            + encodeURIComponent(q)
            + "&count=5&language=es";

        const xhr = new XMLHttpRequest();
        activeXhr = xhr;
        geoTimeoutTimer.restart();

        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) {
                return;
            }
            xhr.onreadystatechange = null;
            if (root.activeXhr === xhr) {
                root.activeXhr = null;
            }
            geoTimeoutTimer.stop();
            root.searching = false;

            if (xhr.status === 200 && xhr.responseText) {
                try {
                    const data = JSON.parse(xhr.responseText);
                    const list = (data && Array.isArray(data.results)) ? data.results : [];
                    root.searchResults = list.map(function(item) {
                        const regionParts = [];
                        if (item.admin1) regionParts.push(item.admin1);
                        if (item.country_code) regionParts.push(item.country_code);
                        return {
                            name: item.name || "",
                            region: regionParts.join(", "),
                            lat: Number(item.latitude),
                            lon: Number(item.longitude)
                        };
                    });
                } catch (err) {
                    root.searchResults = [];
                }
            } else {
                root.searchResults = [];
            }
        };
        xhr.open("GET", url, true);
        xhr.send();
    }

    Timer {
        id: geoDebounceTimer
        interval: 350
        repeat: false
        onTriggered: root.runCitySearch(cityInput.text)
    }

    Timer {
        id: geoTimeoutTimer
        interval: 15000
        repeat: false
        onTriggered: root.abortSearch()
    }

    Component.onDestruction: abortSearch()

    // ========================================================================
    // Card 1: Weather (Open-Meteo city search, unit, refresh interval)
    // ========================================================================
    BentoCard {
        pad: 10
        spacing: Theme.space2

        UiText {
            role: "micro"
            font.weight: Font.DemiBold
            text: Strings.settingsSectionWeather.toUpperCase()
            color: Theme.textMuted
        }

        // Active location + live geocoding search input
        Column {
            width: parent.width
            spacing: 6

            Item {
                width: parent.width
                height: 18

                UiText {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    role: "body"
                    font.weight: Font.DemiBold
                    text: Strings.settingsCitySearchLabel + ": " + SettingsService.weatherCity
                    color: Theme.textPrimary
                }

                UiText {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    role: "micro"
                    tabular: true
                    text: SettingsService.weatherLat.toFixed(4) + ", " + SettingsService.weatherLon.toFixed(4)
                    color: Theme.textMuted
                }
            }

            TextField {
                id: cityInput
                width: parent.width
                fieldHeight: 28
                fontSize: Theme.fontSizeSm
                placeholder: Strings.settingsCitySearchPlaceholder
                onTextChanged: geoDebounceTimer.restart()
            }

            UiText {
                visible: root.searching
                role: "micro"
                text: Strings.settingsCitySearching
                color: Theme.textMuted
            }

            UiText {
                visible: !root.searching && root.searchAttempted && root.searchResults.length === 0 && cityInput.text.trim().length >= 2
                role: "micro"
                text: Strings.settingsCityNoResults
                color: Theme.textMuted
            }

            // Geocoding results list
            Column {
                visible: root.searchResults.length > 0
                width: parent.width
                spacing: 2

                Repeater {
                    model: root.searchResults

                    delegate: Rectangle {
                        required property var modelData
                        width: parent.width
                        height: 30
                        radius: Theme.bentoRowRadius
                        color: Theme.surfaceSecondary

                        StateOverlay {
                            hovered: cityRowMouse.containsMouse
                            pressed: cityRowMouse.pressed
                        }

                        UiText {
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.right: coordTxt.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            role: "body"
                            text: modelData.region.length > 0
                                ? (modelData.name + " · " + modelData.region)
                                : modelData.name
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                        }

                        UiText {
                            id: coordTxt
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            role: "micro"
                            tabular: true
                            text: modelData.lat.toFixed(2) + ", " + modelData.lon.toFixed(2)
                            color: Theme.textMuted
                        }

                        MouseArea {
                            id: cityRowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsService.setWeatherLocation(modelData.name, modelData.lat, modelData.lon);
                                root.searchResults = [];
                                root.searchAttempted = false;
                                cityInput.text = "";
                            }
                        }
                    }
                }
            }
        }

        // Temperature unit (°C | °F)
        SettingsRow {
            objectName: "shell-unit"
            showDivider: true
            title: Strings.settingsWeatherUnitLabel

            SegmentedControl {
                model: [
                    { value: "C", label: "°C" },
                    { value: "F", label: "°F" }
                ]
                currentValue: SettingsService.weatherUnit
                textRole: "caption"
                horizontalPad: 10
                onSelected: function(val) { SettingsService.setWeatherUnit(val); }
            }
        }

        // Passive refresh interval (15 | 30 | 60 min)
        SettingsRow {
            objectName: "shell-refresh"
            showDivider: true
            title: Strings.settingsWeatherRefreshLabel

            SegmentedControl {
                model: [
                    { value: 15, label: "15 min" },
                    { value: 30, label: "30 min" },
                    { value: 60, label: "60 min" }
                ]
                currentValue: SettingsService.weatherRefreshMin
                textRole: "caption"
                tabular: true
                horizontalPad: 7
                onSelected: function(val) { SettingsService.setWeatherRefreshMin(val); }
            }
        }
    }

    // ========================================================================
    // Card 2: Central Island & Notifications
    // ========================================================================
    BentoCard {
        pad: 10
        spacing: Theme.space2

        UiText {
            role: "micro"
            font.weight: Font.DemiBold
            text: Strings.settingsSectionBar.toUpperCase()
            color: Theme.textMuted
        }

        // Clock format (24h | 12h)
        SettingsRow {
            objectName: "shell-clock"
            title: Strings.settingsClockFormatLabel

            SegmentedControl {
                model: [
                    { value: true, label: "24h" },
                    { value: false, label: "12h" }
                ]
                currentValue: SettingsService.clock24h
                textRole: "caption"
                tabular: true
                horizontalPad: 10
                onSelected: function(val) { SettingsService.setClock24h(val); }
            }
        }

        // Show Active Window in island (CeramicSwitch)
        SettingsRow {
            objectName: "shell-activewin"
            showDivider: true
            title: Strings.settingsShowActiveWinLabel
            description: Strings.settingsShowActiveWinDesc

            CeramicSwitch {
                checked: SettingsService.showActiveWindow
                onToggled: function(nextVal) {
                    SettingsService.setShowActiveWindow(nextVal);
                }
            }
        }

        // Live System Metrics in TopBar (off = icon-only 0% idle CPU)
        SettingsRow {
            objectName: "shell-metrics"
            showDivider: true
            title: Strings.monitorBarToggleLabel
            description: Strings.monitorBarToggleDesc

            KjSwitch {
                checked: SettingsService.showBarMetrics
                onToggled: function(nextVal) {
                    SettingsService.setShowBarMetrics(nextVal);
                }
            }
        }

        // SystemTray visible limit (3 | 4 | 5)
        SettingsRow {
            objectName: "shell-tray"
            showDivider: true
            title: Strings.settingsTrayLimitLabel

            SegmentedControl {
                model: [
                    { value: 3, label: "3" },
                    { value: 4, label: "4" },
                    { value: 5, label: "5" }
                ]
                currentValue: SettingsService.trayVisibleLimit
                textRole: "caption"
                tabular: true
                horizontalPad: 10
                onSelected: function(val) { SettingsService.setTrayVisibleLimit(val); }
            }
        }

        // Notification duration (3s | 5s | 8s)
        SettingsRow {
            objectName: "shell-toast"
            showDivider: true
            title: Strings.settingsToastDurationLabel

            SegmentedControl {
                model: [
                    { value: 3, label: "3 s" },
                    { value: 5, label: "5 s" },
                    { value: 8, label: "8 s" }
                ]
                currentValue: SettingsService.toastDurationSec
                textRole: "caption"
                tabular: true
                horizontalPad: 9
                onSelected: function(val) { SettingsService.setToastDurationSec(val); }
            }
        }
    }
}
