pragma Singleton
import QtQuick
import Quickshell

QtObject {
    id: root

    property bool open: false
    readonly property var applications: DesktopEntries.applications
        ? DesktopEntries.applications.values
        : []

    function show() {
        open = true;
    }

    function hide() {
        open = false;
    }

    function toggle() {
        open = !open;
    }

    function filterEntries(rawQuery, entries) {
        const query = (rawQuery || "").trim().toLowerCase();
        const source = entries !== undefined ? entries : root.applications;
        const matches = [];

        for (let i = 0; i < source.length; ++i) {
            const entry = source[i];
            if (!entry || entry.noDisplay || !entry.name) {
                continue;
            }

            if (query.length === 0) {
                matches.push(entry);
                continue;
            }

            const name = entry.name.toLowerCase();
            const genericName = entry.genericName ? entry.genericName.toLowerCase() : "";
            const comment = entry.comment ? entry.comment.toLowerCase() : "";
            const keywords = entry.keywords ? entry.keywords.join(" ").toLowerCase() : "";

            if (
                name.indexOf(query) !== -1 ||
                genericName.indexOf(query) !== -1 ||
                comment.indexOf(query) !== -1 ||
                keywords.indexOf(query) !== -1
            ) {
                matches.push(entry);
            }
        }

        matches.sort(function(a, b) {
            if (query.length > 0) {
                const aStarts = a.name.toLowerCase().indexOf(query) === 0;
                const bStarts = b.name.toLowerCase().indexOf(query) === 0;
                if (aStarts !== bStarts) {
                    return aStarts ? -1 : 1;
                }
            }
            return a.name.localeCompare(b.name, "es");
        });

        return matches;
    }

    function launch(entry) {
        if (!entry) {
            return;
        }
        hide();
        entry.execute();
    }
}
