pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../i18n"

// New versions of the shell in the git clone it was installed from (see install.sh and
// scripts/kj-update-tool). Checked once a few minutes after start and when asked; no polling.
QtObject {
    id: root

    // "idle" | "checking" | "available" | "current" | "unavailable" | "error"
    property string state: "idle"
    property string reason: ""      // why it is unavailable or failed (from the tool)
    property int behind: 0
    property var subjects: []
    property string branch: ""
    property bool terminalOpened: false
    property double lastCheck: 0

    readonly property string toolPath: {
        const base = (Quickshell.env("KJ_SCRIPTS_DIR") || "").trim()
            || ((Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config")) + "/kj-shell/scripts");
        return base + "/kj-update-tool";
    }

    property Process checkProc: Process {
        command: [root.toolPath, "check"]
        stdout: StdioCollector {
            onStreamFinished: root._applyCheck(this.text)
        }
        onExited: function(code) {
            if (root.state === "checking") {
                root.state = "error";
                root.reason = "tool-failed";
            }
        }
    }

    property Process applyProc: Process {
        command: [root.toolPath, "apply"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text || "{}");
                    root.terminalOpened = Boolean(d.ok);
                    if (!d.ok) {
                        root.state = "error";
                        root.reason = d.reason || "tool-failed";
                    }
                } catch (err) {
                    root.state = "error";
                    root.reason = "tool-failed";
                }
            }
        }
    }

    // One check a while after login, when the network is likely up
    property Timer startupCheck: Timer {
        interval: 180000
        running: true
        onTriggered: root.check()
    }

    function _applyCheck(text) {
        let d = null;
        try {
            d = JSON.parse(text || "{}");
        } catch (err) {
            d = null;
        }
        lastCheck = Date.now();
        if (!d) {
            state = "error";
            reason = "tool-failed";
            return;
        }
        reason = d.reason || "";
        branch = d.branch || "";
        behind = d.behind || 0;
        subjects = Array.isArray(d.subjects) ? d.subjects : [];
        if (d.ok) {
            state = d.available ? "available" : "current";
        } else {
            state = (reason === "fetch-failed") ? "error" : "unavailable";
        }
    }

    function check() {
        if (checkProc.running) {
            return;
        }
        startupCheck.stop();
        terminalOpened = false;
        state = "checking";
        checkProc.running = true;
    }

    // Checks again when the last result is older than maxAgeMs (or there is none)
    function checkIfStale(maxAgeMs) {
        if (state === "checking" || (lastCheck > 0 && Date.now() - lastCheck < maxAgeMs)) {
            return;
        }
        check();
    }

    // Opens a terminal that pulls the clone and runs its install.sh (may ask for sudo)
    function apply() {
        if (!applyProc.running) {
            applyProc.running = true;
        }
    }
}
