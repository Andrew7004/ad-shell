pragma Singleton
import QtQuick
import Quickshell.Services.Mpris

// Event-driven MPRIS media service (0% idle CPU; progress timer runs ONLY while MediaPopover or LockScreen is visible).
QtObject {
    id: root

    property int preferredIndex: -1
    property real positionSec: 0

    readonly property var players: (Mpris.players && Mpris.players.values)
        ? Mpris.players.values
        : []

    readonly property int playerCount: players.length

    readonly property int activeIndex: {
        const list = root.players;
        if (!list || list.length === 0) {
            return -1;
        }
        if (preferredIndex >= 0 && preferredIndex < list.length && list[preferredIndex]) {
            return preferredIndex;
        }
        // Prefer any actively playing player
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].isPlaying) {
                return i;
            }
        }
        // Fallback to first player with a track title
        for (let j = 0; j < list.length; ++j) {
            if (list[j] && list[j].trackTitle && String(list[j].trackTitle).trim().length > 0) {
                return j;
            }
        }
        return 0;
    }

    readonly property var activePlayer: (activeIndex >= 0 && activeIndex < players.length)
        ? players[activeIndex]
        : null

    readonly property bool hasPlayer: activePlayer !== null
    readonly property bool isPlaying: activePlayer ? Boolean(activePlayer.isPlaying) : false
    readonly property string playerName: (activePlayer && activePlayer.identity)
        ? String(activePlayer.identity).trim()
        : ""
    readonly property string trackTitle: (activePlayer && activePlayer.trackTitle)
        ? String(activePlayer.trackTitle).trim()
        : ""
    readonly property string trackArtist: (activePlayer && activePlayer.trackArtist)
        ? String(activePlayer.trackArtist).trim()
        : ""
    readonly property string trackAlbum: (activePlayer && activePlayer.trackAlbum)
        ? String(activePlayer.trackAlbum).trim()
        : ""
    readonly property string artUrl: (activePlayer && activePlayer.trackArtUrl)
        ? String(activePlayer.trackArtUrl).trim()
        : ""
    readonly property string displayTitle: trackTitle.length > 0 ? trackTitle : playerName
    readonly property string displaySubtitle: {
        if (trackArtist.length > 0 && trackAlbum.length > 0) {
            return trackArtist + " · " + trackAlbum;
        }
        if (trackArtist.length > 0) {
            return trackArtist;
        }
        if (trackAlbum.length > 0) {
            return trackAlbum;
        }
        return playerName;
    }

    readonly property bool canPlayPause: activePlayer
        ? Boolean(activePlayer.canTogglePlaying || activePlayer.canPlay || activePlayer.canPause)
        : false
    readonly property bool canGoNext: activePlayer ? Boolean(activePlayer.canGoNext) : false
    readonly property bool canGoPrevious: activePlayer ? Boolean(activePlayer.canGoPrevious) : false
    readonly property bool canSeek: activePlayer
        ? Boolean(activePlayer.canSeek && activePlayer.positionSupported)
        : false
    readonly property real lengthSec: (activePlayer && activePlayer.lengthSupported && activePlayer.length > 0)
        ? Number(activePlayer.length)
        : 0
    readonly property real progressRatio: lengthSec > 0
        ? Math.max(0, Math.min(1, positionSec / lengthSec))
        : 0

    // Visible UI needs live 1s progress ticker ONLY while MediaPopover or LockScreen is open
    readonly property bool needsPositionTick: hasPlayer
        && isPlaying
        && lengthSec > 0
        && (ControlCenterService.activePopover === "media" || LockService.locked)

    function syncPositionNow() {
        if (activePlayer && activePlayer.positionSupported) {
            const p = Number(activePlayer.position);
            if (!isNaN(p) && p >= 0) {
                root.positionSec = lengthSec > 0 ? Math.min(lengthSec, p) : p;
                return;
            }
        }
        root.positionSec = 0;
    }

    onActivePlayerChanged: syncPositionNow()
    onTrackTitleChanged: syncPositionNow()
    onIsPlayingChanged: syncPositionNow()
    onNeedsPositionTickChanged: {
        if (needsPositionTick) {
            syncPositionNow();
        }
    }

    // 1 Hz UI-only progress ticker (0% idle CPU when popover and LockScreen are closed)
    property Timer positionTimer: Timer {
        interval: 1000
        repeat: true
        running: root.needsPositionTick
        onTriggered: {
            if (root.activePlayer && root.activePlayer.positionSupported) {
                root.activePlayer.positionChanged();
                root.syncPositionNow();
            }
        }
    }

    function cyclePlayer() {
        if (players.length <= 1) {
            return;
        }
        preferredIndex = (activeIndex + 1) % players.length;
        syncPositionNow();
    }

    function togglePlay() {
        if (!activePlayer || !canPlayPause) {
            return;
        }
        if (activePlayer.canTogglePlaying) {
            activePlayer.togglePlaying();
        } else if (activePlayer.isPlaying && activePlayer.canPause) {
            activePlayer.pause();
        } else if (!activePlayer.isPlaying && activePlayer.canPlay) {
            activePlayer.play();
        }
    }

    function next() {
        if (activePlayer && canGoNext) {
            activePlayer.next();
        }
    }

    function previous() {
        if (activePlayer && canGoPrevious) {
            activePlayer.previous();
        }
    }

    function seekRelative(deltaSec) {
        if (!activePlayer || !canSeek) {
            return;
        }
        const base = Number(activePlayer.position) || root.positionSec || 0;
        const maxVal = lengthSec > 0 ? lengthSec : (base + Math.max(0, deltaSec));
        const target = Math.max(0, Math.min(maxVal, base + deltaSec));
        activePlayer.position = target;
        root.positionSec = target;
    }

    function seekTo(targetSec) {
        if (!activePlayer || !canSeek || lengthSec <= 0) {
            return;
        }
        const target = Math.max(0, Math.min(lengthSec, Number(targetSec) || 0));
        activePlayer.position = target;
        root.positionSec = target;
    }

    function formatTime(sec) {
        const total = Math.max(0, Math.floor(Number(sec) || 0));
        const h = Math.floor(total / 3600);
        const m = Math.floor((total % 3600) / 60);
        const s = total % 60;
        const mm = m < 10 ? ("0" + m) : String(m);
        const ss = s < 10 ? ("0" + s) : String(s);
        return h > 0 ? (h + ":" + mm + ":" + ss) : (mm + ":" + ss);
    }
}
