import QtQuick
import QtMultimedia
import "../../theme"

// Dynamically loaded QtMultimedia video playback surface (only instantiated for video files).
Item {
    id: root

    property url sourceUrl: ""
    signal fullscreenRequested()
    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState
    readonly property int positionMs: player.position
    readonly property int durationMs: player.duration
    readonly property bool muted: audioOut.muted
    readonly property bool hasError: player.error !== MediaPlayer.NoError
    readonly property string errorText: player.errorString || ""

    function togglePlay() {
        if (player.playbackState === MediaPlayer.PlayingState) {
            player.pause();
        } else {
            if (player.duration > 0 && player.position >= player.duration - 250) {
                player.position = 0;
            }
            player.play();
        }
    }

    function seekTo(ms) {
        if (player.duration <= 0) {
            return;
        }
        player.position = Math.max(0, Math.min(player.duration, Math.round(ms)));
    }

    function seekRelative(deltaMs) {
        seekTo(player.position + deltaMs);
    }

    function toggleMute() {
        audioOut.muted = !audioOut.muted;
    }

    function stopPlayback() {
        player.stop();
        player.source = "";
    }

    onSourceUrlChanged: {
        player.stop();
        if (String(sourceUrl).length > 0) {
            player.source = sourceUrl;
            player.play();
        }
    }

    Component.onCompleted: {
        if (String(sourceUrl).length > 0) {
            player.source = sourceUrl;
            player.play();
        }
    }

    Component.onDestruction: {
        player.stop();
        player.source = "";
    }

    AudioOutput {
        id: audioOut
        volume: 1.0
    }

    MediaPlayer {
        id: player
        audioOutput: audioOut
        videoOutput: videoOut
    }

    VideoOutput {
        id: videoOut
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectFit
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                root.fullscreenRequested();
            } else {
                root.togglePlay();
            }
        }
        onDoubleClicked: function(mouse) {
            if (mouse.button === Qt.LeftButton) {
                root.fullscreenRequested();
            }
        }
    }
}
