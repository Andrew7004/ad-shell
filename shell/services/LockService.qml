pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pam
import "../i18n"

QtObject {
    id: root

    property bool locked: false
    property bool authenticating: false
    property string statusMessage: ""
    property string pendingPassword: ""

    property PamContext pam: PamContext {
        config: "login"

        onPamMessage: {
            if (responseRequired) {
                const secret = root.pendingPassword;
                root.pendingPassword = "";
                respond(secret);
            }
        }

        onCompleted: function(result) {
            root.pendingPassword = "";
            root.authenticating = false;

            if (result === PamResult.Success) {
                root.statusMessage = "";
                root.locked = false;
            } else {
                root.statusMessage = Strings.lockAuthFailed;
            }
        }

        onError: {
            root.pendingPassword = "";
            root.authenticating = false;
            root.statusMessage = Strings.lockAuthFailed;
        }
    }

    function lock() {
        LauncherService.hide();
        ControlCenterService.hide();
        pendingPassword = "";
        authenticating = false;
        statusMessage = "";
        locked = true;
    }

    function suspend() {
        Quickshell.execDetached(["systemctl", "suspend"]);
    }

    function lockAndSuspend() {
        lock();
        suspend();
    }

    function submitPassword(rawPassword) {
        if (!locked || authenticating) {
            return;
        }
        statusMessage = "";
        authenticating = true;
        pendingPassword = rawPassword || "";
        if (!pam.start()) {
            pendingPassword = "";
            authenticating = false;
            statusMessage = Strings.lockAuthFailed;
        }
    }

    function cancelAuth() {
        pendingPassword = "";
        authenticating = false;
        statusMessage = "";
        if (pam.active) {
            pam.abort();
        }
    }
}
