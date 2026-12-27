pragma Singleton
import QtQuick
import "../i18n"

QtObject {
    id: root

    // Configurable location & display preferences (configured in Settings -> Bar & Weather)
    property string city: Strings.weatherDefaultCity
    property real latitude: 0.0
    property real longitude: 0.0
    property string unit: "C" // "C" | "F"
    property int refreshMinutes: 30 // 15 | 30 | 60

    readonly property int displayTemperature: formatTemp(temperature)
    readonly property int displayApparentTemperature: formatTemp(apparentTemperature)

    function formatTemp(celsius) {
        if (root.unit === "F") {
            return Math.round((Number(celsius) * 9 / 5) + 32);
        }
        return Math.round(Number(celsius));
    }

    function setLocation(cityName, lat, lon) {
        const cleanCity = (cityName || "").trim();
        if (cleanCity.length === 0 || isNaN(lat) || isNaN(lon)) {
            return;
        }
        const changed = (city !== cleanCity || Math.abs(latitude - lat) > 0.0001 || Math.abs(longitude - lon) > 0.0001);
        city = cleanCity;
        latitude = lat;
        longitude = lon;
        if (changed) {
            isLoading = false;
            refresh();
        }
    }

    property bool hasData: false
    property bool isLoading: false
    property bool offline: false
    property var activeXhr: null

    property int temperature: 0
    property int apparentTemperature: 0
    property int humidity: 0
    property int windSpeed: 0
    property int weatherCode: 0
    property bool isDay: true
    property string conditionLabel: Strings.weatherClear
    property string conditionKey: "clear-day" // "clear-day" | "partly-cloudy" | "cloudy" | "rain" | "storm" | "clear-night"
    property string iconName: "sun"
    property var forecastSlots: [] // [{ time: "03:00", temp: 20, icon: "moon", condition: "clear-night" }, ...]

    function labelForWmo(code) {
        if (code === 0) {
            return Strings.weatherClear;
        }
        if (code === 1 || code === 2) {
            return Strings.weatherPartlyCloudy;
        }
        if (code === 3) {
            return Strings.weatherCloudy;
        }
        if (code === 45 || code === 48) {
            return Strings.weatherFog;
        }
        if (code >= 51 && code <= 57) {
            return Strings.weatherDrizzle;
        }
        if ((code >= 61 && code <= 67) || (code >= 80 && code <= 82)) {
            return Strings.weatherRain;
        }
        if ((code >= 71 && code <= 77) || code === 85 || code === 86) {
            return Strings.weatherSnow;
        }
        if (code >= 95 && code <= 99) {
            return Strings.weatherStorm;
        }
        return Strings.weatherCloudy;
    }

    function conditionForWmo(code, dayFlag) {
        if (code === 0) {
            return dayFlag ? "clear-day" : "clear-night";
        }
        if (code === 1 || code === 2) {
            return dayFlag ? "partly-cloudy" : "cloudy";
        }
        if (code === 3 || code === 45 || code === 48) {
            return "cloudy";
        }
        if ((code >= 51 && code <= 67) || (code >= 71 && code <= 86)) {
            return "rain";
        }
        if (code >= 95 && code <= 99) {
            return "storm";
        }
        return dayFlag ? "partly-cloudy" : "cloudy";
    }

    function iconForWmo(code, dayFlag) {
        if (code === 0) {
            return dayFlag ? "sun" : "moon";
        }
        if (code === 1 || code === 2) {
            return dayFlag ? "cloud-sun" : "cloud";
        }
        if (code === 3 || code === 45 || code === 48) {
            return "cloud";
        }
        if ((code >= 51 && code <= 67) || (code >= 71 && code <= 86)) {
            return "cloud-rain";
        }
        if (code >= 95 && code <= 99) {
            return "cloud-lightning";
        }
        return dayFlag ? "cloud-sun" : "cloud";
    }

    function parsePayload(rawText) {
        try {
            const data = JSON.parse(rawText);
            if (!data || !data.current) {
                root.offline = true;
                return;
            }

            const cur = data.current;
            const code = Number(cur.weather_code || 0);
            const dayFlag = Number(cur.is_day) === 1;

            root.temperature = Math.round(Number(cur.temperature_2m || 0));
            root.apparentTemperature = Math.round(Number(cur.apparent_temperature || 0));
            root.humidity = Math.round(Number(cur.relative_humidity_2m || 0));
            root.windSpeed = Math.round(Number(cur.wind_speed_10m || 0));
            root.weatherCode = code;
            root.isDay = dayFlag;
            root.conditionLabel = root.labelForWmo(code);
            root.conditionKey = root.conditionForWmo(code, dayFlag);
            root.iconName = root.iconForWmo(code, dayFlag);

            // Build next 4 forecast slots in 3-hour steps
            const slots = [];
            if (data.hourly && Array.isArray(data.hourly.time)) {
                const times = data.hourly.time;
                const temps = data.hourly.temperature_2m || [];
                const codes = data.hourly.weather_code || [];
                const days = data.hourly.is_day || [];
                const curTimeStr = (data.current && data.current.time) ? String(data.current.time) : "";
                const nowMs = Date.now();

                let startIdx = -1;
                for (let i = 0; i < times.length; ++i) {
                    const iso = String(times[i] || "");
                    if (curTimeStr.length >= 16) {
                        if (iso > curTimeStr) {
                            startIdx = i;
                            break;
                        }
                    } else {
                        const tMs = Date.parse(iso);
                        if (!isNaN(tMs) && tMs > nowMs) {
                            startIdx = i;
                            break;
                        }
                    }
                }

                if (startIdx >= 0) {
                    for (let k = 0; k < 4; ++k) {
                        const idx = startIdx + (k * 3);
                        if (idx >= times.length) {
                            break;
                        }
                        const iso = String(times[idx] || "");
                        const hhmm = iso.length >= 16 ? iso.slice(11, 16) : iso;
                        const sCode = Number(codes[idx] || 0);
                        const sDay = Number(days[idx]) === 1;
                        slots.push({
                            time: hhmm,
                            temp: Math.round(Number(temps[idx] || 0)),
                            icon: root.iconForWmo(sCode, sDay),
                            condition: root.conditionForWmo(sCode, sDay)
                        });
                    }
                }
            }

            root.forecastSlots = slots;
            root.hasData = true;
            root.offline = false;
        } catch (err) {
            root.offline = true;
        }
    }

    function refresh() {
        if (isLoading || (city || "").trim().length === 0) {
            return;
        }
        isLoading = true;

        const url = "https://api.open-meteo.com/v1/forecast"
            + "?latitude=" + encodeURIComponent(String(root.latitude))
            + "&longitude=" + encodeURIComponent(String(root.longitude))
            + "&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,wind_speed_10m"
            + "&hourly=temperature_2m,weather_code,is_day"
            + "&forecast_days=2"
            + "&timezone=auto";

        const xhr = new XMLHttpRequest();
        root.activeXhr = xhr;
        requestTimeoutTimer.restart();

        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) {
                return;
            }
            xhr.onreadystatechange = null;
            if (root.activeXhr === xhr) {
                root.activeXhr = null;
            }
            requestTimeoutTimer.stop();
            root.isLoading = false;
            if (xhr.status === 200 && xhr.responseText) {
                root.parsePayload(xhr.responseText);
            } else {
                root.offline = true;
            }
        };
        xhr.open("GET", url, true);
        xhr.send();
    }

    // One-shot 15s network timeout guard (0% idle CPU; aborts stalled Open-Meteo requests)
    property Timer requestTimeoutTimer: Timer {
        interval: 15000
        repeat: false
        onTriggered: {
            if (root.activeXhr) {
                const stalled = root.activeXhr;
                root.activeXhr = null;
                stalled.onreadystatechange = null;
                try {
                    stalled.abort();
                } catch (err) {
                    // Ignore abort errors on already-closed XHR
                }
            }
            root.isLoading = false;
            root.offline = true;
        }
    }

    // Passive refresh timer (0% idle CPU, zero external processes)
    property Timer passiveRefreshTimer: Timer {
        interval: Math.max(5, root.refreshMinutes) * 60 * 1000
        repeat: true
        running: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: refresh()
}
