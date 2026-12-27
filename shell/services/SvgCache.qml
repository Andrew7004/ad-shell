pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: root

    // Plain in-memory cache: iconName -> raw SVG string (read at most once per session)
    property var _cache: ({})
    property var _queue: []
    property string _loadingName: ""

    // Bumped only when a newly loaded SVG enters _cache
    property int version: 0

    function isValidName(name) {
        return Boolean(name && /^[a-zA-Z0-9_-]+$/.test(name));
    }

    function resolveSvgPath(name) {
        if (!isValidName(name)) {
            return "";
        }
        const relPath = (name === "kj-logo" || name.indexOf("distro-") === 0)
            ? ("../assets/icons/" + name + ".svg")
            : ("../assets/icons/lucide/" + name + ".svg");
        const resolved = String(Qt.resolvedUrl(relPath));
        return resolved.startsWith("file://") ? resolved.slice(7) : resolved;
    }

    // Pure read-only lookup safe for QML property bindings (zero side effects)
    function lookup(name, _cacheVersion) {
        if (!name || name.length === 0) {
            return "";
        }
        return Object.prototype.hasOwnProperty.call(_cache, name) ? _cache[name] : "";
    }

    // Imperative request triggered from Icon lifecycle handlers
    function request(name) {
        if (!isValidName(name)) {
            return;
        }
        if (Object.prototype.hasOwnProperty.call(_cache, name)) {
            return;
        }
        if (_loadingName === name || _queue.indexOf(name) !== -1) {
            return;
        }
        _queue.push(name);
        if (_loadingName.length === 0) {
            Qt.callLater(_loadNext);
        }
    }

    function _loadNext() {
        if (_loadingName.length > 0 || _queue.length === 0) {
            return;
        }
        const nextName = _queue.shift();
        if (Object.prototype.hasOwnProperty.call(_cache, nextName)) {
            _loadNext();
            return;
        }

        const nextPath = resolveSvgPath(nextName);
        if (nextPath.length === 0) {
            _cache[nextName] = "";
            version += 1;
            _loadNext();
            return;
        }

        _loadingName = nextName;
        svgReader.path = nextPath;
    }

    property FileView svgReader: FileView {
        preload: true
        blockLoading: false
        printErrors: false

        onLoaded: {
            if (root._loadingName.length > 0) {
                root._cache[root._loadingName] = text() || "";
                root._loadingName = "";
                root.version += 1;
                Qt.callLater(root._loadNext);
            }
        }

        onLoadFailed: {
            if (root._loadingName.length > 0) {
                root._cache[root._loadingName] = "";
                root._loadingName = "";
                root.version += 1;
                Qt.callLater(root._loadNext);
            }
        }
    }
}
