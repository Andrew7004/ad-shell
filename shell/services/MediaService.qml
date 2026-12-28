pragma Singleton
import QtQuick

// Lightweight lazy media viewer state (0% idle RAM/CPU when closed).
QtObject {
    id: root

    property bool open: false
    property var playlist: []
    property int currentIndex: -1

    readonly property var currentItem: (currentIndex >= 0 && currentIndex < playlist.length)
        ? playlist[currentIndex]
        : null
    readonly property string currentPath: currentItem ? (currentItem.path || "") : ""
    readonly property string currentName: currentItem ? (currentItem.name || "") : ""
    readonly property string currentKind: currentItem ? (currentItem.kind || "image") : "image"
    readonly property int currentSize: currentItem ? (Number(currentItem.size) || 0) : 0
    readonly property bool isVideo: currentKind === "video"
    readonly property bool isSvg: currentKind === "image" && currentPath.toLowerCase().endsWith(".svg")
    readonly property bool svgTooLarge: isSvg && currentSize > 8 * 1024 * 1024
    readonly property bool isAnimated: currentKind === "image" && currentPath.toLowerCase().endsWith(".gif")

    readonly property var imageExts: [".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".svg", ".avif", ".ico", ".tiff", ".tif"]
    readonly property var videoExts: [".mp4", ".mkv", ".webm", ".mov", ".avi", ".m4v", ".flv", ".wmv"]

    function kindForPath(pathStr) {
        if (!pathStr || typeof pathStr !== "string") {
            return "";
        }
        const low = pathStr.toLowerCase();
        for (let i = 0; i < imageExts.length; ++i) {
            if (low.endsWith(imageExts[i])) {
                return "image";
            }
        }
        for (let j = 0; j < videoExts.length; ++j) {
            if (low.endsWith(videoExts[j])) {
                return "video";
            }
        }
        return "";
    }

    function isSupportedMediaPath(pathStr) {
        return kindForPath(pathStr).length > 0;
    }

    function _basename(pathStr) {
        const s = String(pathStr || "").replace(/\/+$/, "");
        const idx = s.lastIndexOf("/");
        return idx >= 0 ? s.slice(idx + 1) : s;
    }

    function openMedia(targetPath, siblingItems) {
        const clean = (targetPath || "").trim();
        if (clean.length === 0 || !clean.startsWith("/") || clean.indexOf("\u0000") !== -1) {
            return false;
        }
        const targetKind = kindForPath(clean);
        if (targetKind.length === 0) {
            return false;
        }

        const list = [];
        let foundIdx = -1;
        if (Array.isArray(siblingItems) && siblingItems.length > 0) {
            for (let i = 0; i < siblingItems.length; ++i) {
                const it = siblingItems[i];
                if (!it || !it.path || it.isDir) {
                    continue;
                }
                const k = kindForPath(it.path);
                if (k.length === 0) {
                    continue;
                }
                if (it.path === clean) {
                    foundIdx = list.length;
                }
                list.push({
                    path: it.path,
                    name: it.name || _basename(it.path),
                    kind: k,
                    size: Number(it.size) || 0
                });
            }
        }

        if (foundIdx < 0) {
            foundIdx = list.length;
            list.push({
                path: clean,
                name: _basename(clean),
                kind: targetKind
            });
        }

        root.playlist = list;
        root.currentIndex = foundIdx;
        root.open = true;
        return true;
    }

    function next() {
        if (playlist.length <= 1) {
            return;
        }
        currentIndex = (currentIndex + 1) % playlist.length;
    }

    function prev() {
        if (playlist.length <= 1) {
            return;
        }
        currentIndex = (currentIndex - 1 + playlist.length) % playlist.length;
    }

    function close() {
        open = false;
    }

    function clearPlaylist() {
        if (!open) {
            playlist = [];
            currentIndex = -1;
        }
    }
}
