pragma Singleton
import QtQuick
import Quickshell

// Lightweight on-demand UI sound player backed by PipeWire's pw-play (0% idle RAM/CPU).
QtObject {
    id: root

    property bool enabled: true
    property real volume: 0.60
    property bool captureSounds: true
    property bool notificationSounds: true

    readonly property var validSounds: ({
        "shutter": "capture",
        "rec-start": "capture",
        "rec-stop": "capture",
        "notify": "notification",
        "alert": "notification"
    })

    function resolveSoundPath(name) {
        if (!name || !Object.prototype.hasOwnProperty.call(validSounds, name)) {
            return "";
        }
        const resolved = String(Qt.resolvedUrl("../assets/sounds/" + name + ".wav"));
        return resolved.startsWith("file://") ? resolved.slice(7) : resolved;
    }

    function play(name, forcePreview) {
        if (!name || !Object.prototype.hasOwnProperty.call(validSounds, name)) {
            return;
        }
        if (AudioService.muted) {
            return;
        }
        if (!forcePreview) {
            if (!root.enabled) {
                return;
            }
            const cat = validSounds[name];
            if (cat === "capture" && !root.captureSounds) {
                return;
            }
            if (cat === "notification" && !root.notificationSounds) {
                return;
            }
        }
        const path = resolveSoundPath(name);
        if (path.length === 0) {
            return;
        }
        const vol = Math.max(0.05, Math.min(1.0, Number(root.volume) || 0.6));
        Quickshell.execDetached(["pw-play", "--volume", vol.toFixed(2), path]);
    }
}
