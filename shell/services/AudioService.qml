pragma Singleton
import QtQuick
import Quickshell.Services.Pipewire

QtObject {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool available: Boolean(sink && sink.audio)
    readonly property bool muted: available ? Boolean(sink.audio.muted) : false
    readonly property real volume: available && !isNaN(sink.audio.volume) ? sink.audio.volume : 0
    readonly property int volumePercent: Math.round(Math.max(0, Math.min(1.5, volume)) * 100)
    readonly property string sinkName: sink ? (sink.description || sink.nickname || sink.name || "") : ""

    property bool osdVisible: false

    property PwObjectTracker sinkTracker: PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    // Single-shot auto-hide timer (never polls; only runs while OSD is shown)
    property Timer osdHideTimer: Timer {
        interval: 1600
        repeat: false
        onTriggered: root.osdVisible = false
    }

    function showOsd() {
        osdVisible = true;
        osdHideTimer.restart();
    }

    function setVolume(nextVal, triggerOsd) {
        if (!available) {
            return;
        }
        const clamped = Math.max(0, Math.min(1.0, nextVal));
        if (clamped > 0 && sink.audio.muted) {
            sink.audio.muted = false;
        }
        sink.audio.volume = clamped;
        if (triggerOsd) {
            showOsd();
        }
    }

    function stepVolume(delta) {
        setVolume(volume + delta, true);
    }

    function toggleMute(triggerOsd) {
        if (!available) {
            return;
        }
        sink.audio.muted = !sink.audio.muted;
        if (triggerOsd !== false) {
            showOsd();
        }
    }
}
