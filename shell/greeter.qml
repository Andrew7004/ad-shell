import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd
import "theme"
import "i18n"
import "components"
import "components/ui"

ShellRoot {
    id: root

    property string pendingPassword: ""
    property string rememberedUser: ""
    property string lastSubmittedUser: ""
    property string statusMessage: Greetd.available ? "" : Strings.greeterUnavailable
    property bool isError: !Greetd.available
    property bool busy: false
    property bool awaitingResponse: false
    property bool echoResponse: false
    property bool launching: false

    function sanitizeUsername(raw) {
        const value = (raw || "").trim();
        return /^[a-zA-Z_][a-zA-Z0-9_.-]{0,31}$/.test(value) ? value : "";
    }

    FileView {
        id: lastUserFile
        path: "/var/cache/kj-shell/last-user"
        preload: true
        blockWrites: true
        atomicWrites: true
        printErrors: false

        onLoaded: {
            const candidate = root.sanitizeUsername(text());
            if (candidate.length > 0) {
                root.rememberedUser = candidate;
            }
        }
    }

    // Detected Wayland sessions from /usr/share/wayland-sessions (with safe fallback)
    property var sessions: [
        { name: "Umbriel", command: ["start-umbriel"] }
    ]
    property int selectedSessionIndex: 0

    readonly property var activeSession: (selectedSessionIndex >= 0 && selectedSessionIndex < sessions.length)
        ? sessions[selectedSessionIndex]
        : { name: "Umbriel", command: ["start-umbriel"] }

    function parseExecCommand(rawExec) {
        const trimmed = (rawExec || "").trim();
        if (trimmed.length === 0) {
            return ["start-umbriel"];
        }
        return trimmed.split(/\s+/).filter(function(part) {
            return part.length > 0 && !part.startsWith("%");
        });
    }

    function parseWaylandSessions(rawOutput) {
        const lines = (rawOutput || "").split("\n");
        const byFile = {};

        for (let i = 0; i < lines.length; ++i) {
            const line = lines[i].trim();
            if (line.length === 0) {
                continue;
            }
            const sep = line.indexOf(":");
            if (sep === -1) {
                continue;
            }
            const filePath = line.slice(0, sep);
            if (!filePath.endsWith(".desktop")) {
                continue;
            }
            const entryLine = line.slice(sep + 1);
            if (!byFile[filePath]) {
                byFile[filePath] = { name: "", exec: "" };
            }
            if (entryLine.startsWith("Name=") && byFile[filePath].name.length === 0) {
                byFile[filePath].name = entryLine.slice(5).trim();
            } else if (entryLine.startsWith("Exec=") && byFile[filePath].exec.length === 0) {
                byFile[filePath].exec = entryLine.slice(5).trim();
            }
        }

        const parsed = [];
        const keys = Object.keys(byFile).sort();
        for (let i = 0; i < keys.length; ++i) {
            const item = byFile[keys[i]];
            if (item.name.length > 0 && item.exec.length > 0) {
                parsed.push({
                    name: item.name,
                    command: parseExecCommand(item.exec)
                });
            }
        }

        if (parsed.length > 0) {
            let defaultIndex = 0;
            for (let i = 0; i < parsed.length; ++i) {
                if (parsed[i].name.toLowerCase() === "umbriel") {
                    defaultIndex = i;
                    break;
                }
            }
            sessions = parsed;
            selectedSessionIndex = defaultIndex;
        }
    }

    function cycleSession(step) {
        if (sessions.length <= 1 || busy || launching) {
            return;
        }
        selectedSessionIndex = (selectedSessionIndex + step + sessions.length) % sessions.length;
    }

    Process {
        id: sessionDiscoveryProcess
        command: ["grep", "-r", "-H", "-E", "^(Name|Exec)=", "/usr/share/wayland-sessions"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: root.parseWaylandSessions(this.text)
        }
    }

    Process {
        id: quitCompositorProcess
        command: ["umbriel", "msg", "session-quit", "skip-confirmation"]
        onExited: Qt.quit()
    }

    function submitCredentials(username, password) {
        if (!Greetd.available || busy || launching) {
            return;
        }

        const cleanUser = (username || "").trim();
        if (cleanUser.length === 0) {
            isError = true;
            statusMessage = Strings.greeterUserRequired;
            return;
        }

        isError = false;
        statusMessage = "";

        if (awaitingResponse && Greetd.state === GreetdState.Authenticating) {
            busy = true;
            awaitingResponse = false;
            Greetd.respond(password || "");
            return;
        }

        busy = true;
        lastSubmittedUser = cleanUser;
        pendingPassword = password || "";
        Greetd.createSession(cleanUser);
    }

    function resetAuth() {
        pendingPassword = "";
        busy = false;
        awaitingResponse = false;
        echoResponse = false;
        isError = false;
        statusMessage = "";
        if (Greetd.available && Greetd.state !== GreetdState.Inactive && !launching) {
            Greetd.cancelSession();
        }
    }

    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echo) {
            root.echoResponse = echo;

            if (error && message && message.length > 0) {
                root.isError = true;
                root.statusMessage = message;
            }

            if (responseRequired) {
                if (root.pendingPassword.length > 0) {
                    const secret = root.pendingPassword;
                    root.pendingPassword = "";
                    Greetd.respond(secret);
                } else {
                    root.busy = false;
                    root.awaitingResponse = true;
                    if (message && message.length > 0) {
                        root.statusMessage = message;
                    }
                }
            } else {
                if (message && message.length > 0) {
                    root.statusMessage = message;
                }
                Greetd.respond("");
            }
        }

        function onReadyToLaunch() {
            const validUser = root.sanitizeUsername(root.lastSubmittedUser);
            if (validUser.length > 0) {
                lastUserFile.setText(validUser + "\n");
            }
            root.pendingPassword = "";
            root.busy = true;
            root.launching = true;
            root.isError = false;
            root.statusMessage = Strings.greeterLaunching;
            Greetd.launch(root.activeSession.command, [], false);
        }

        function onLaunched() {
            quitCompositorProcess.running = true;
        }

        function onAuthFailure(message) {
            root.pendingPassword = "";
            root.busy = false;
            root.awaitingResponse = false;
            root.echoResponse = false;
            root.isError = true;
            root.statusMessage = (message && message.length > 0) ? message : Strings.greeterAuthFailed;
            if (Greetd.state !== GreetdState.Inactive) {
                Greetd.cancelSession();
            }
        }

        function onError(err) {
            root.pendingPassword = "";
            root.busy = false;
            root.awaitingResponse = false;
            root.isError = true;
            root.statusMessage = (err && err.length > 0) ? err : Strings.greeterAuthFailed;
        }
    }

    SystemClock {
        id: systemClock
        precision: SystemClock.Minutes
    }

    // Sharp native QHD wallpaper on WlrLayer.Background (blur applies only to kj-auth cards)
    WallpaperLayer {}

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: greeterWindow
            required property var modelData

            readonly property bool isPrimary: !Quickshell.screens
                || Quickshell.screens.length <= 1
                || (modelData && Quickshell.screens[0] && modelData.name === Quickshell.screens[0].name)

            screen: modelData

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            WlrLayershell.namespace: "kj-auth"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: isPrimary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Item {
                anchors.fill: parent

                // Top-center localized clock inside frosted 14px island (backdrop stays sharp)
                Rectangle {
                    visible: greeterWindow.isPrimary
                    anchors.top: parent.top
                    anchors.topMargin: Theme.space6
                    anchors.horizontalCenter: parent.horizontalCenter
                    height: greeterClockText.implicitHeight + Theme.space3 * 2
                    implicitWidth: greeterClockText.implicitWidth + Theme.space4 * 2
                    radius: Theme.radiusIsland
                    color: Theme.surfaceFrosted
                    border.width: Theme.borderWidth
                    border.color: Theme.borderFrosted

                    UiText {
                        id: greeterClockText
                        anchors.centerIn: parent
                        role: "display"
                        tabular: true
                        text: Strings.formatClock(systemClock.date)
                        color: Theme.textPrimary
                    }
                }

                // Unified 380px matte login card (no decorative badges)
                SurfaceCard {
                    id: loginCard
                    visible: greeterWindow.isPrimary
                    width: Theme.authCardWidth
                    height: cardColumn.implicitHeight + Theme.space6 * 2
                    anchors.centerIn: parent

                    function applyRememberedUser() {
                        if (root.rememberedUser.length > 0 && userField.text.length === 0) {
                            userField.text = root.rememberedUser;
                            if (greeterWindow.isPrimary) {
                                passwordField.focusInput();
                            }
                        }
                    }

                    Component.onCompleted: {
                        if (greeterWindow.isPrimary) {
                            if (root.rememberedUser.length > 0) {
                                applyRememberedUser();
                            } else {
                                userField.focusInput();
                            }
                        }
                    }

                    Connections {
                        target: root
                        function onRememberedUserChanged() {
                            loginCard.applyRememberedUser();
                        }
                    }

                    Column {
                        id: cardColumn
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Theme.space6
                        spacing: Theme.space4

                        UiText {
                            width: parent.width
                            role: "title"
                            text: Strings.greeterTitle
                            color: Theme.textPrimary
                        }

                        Rectangle {
                            width: parent.width
                            height: Theme.borderWidth
                            color: Theme.borderSubtle
                        }

                        // Wayland session selector (only place where "Umbriel" appears as technical data)
                        Column {
                            width: parent.width
                            spacing: Theme.space1

                            UiText {
                                role: "body"
                                text: Strings.greeterSessionLabel
                                color: Theme.textSecondary
                            }

                            Rectangle {
                                width: parent.width
                                height: 40
                                radius: Theme.barRadius
                                color: Theme.surfaceSecondary
                                border.width: Theme.borderWidth
                                border.color: Theme.borderSubtle

                                UiText {
                                    anchors.left: parent.left
                                    anchors.leftMargin: Theme.space3
                                    anchors.right: sessionControls.left
                                    anchors.rightMargin: Theme.space2
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "body"
                                    text: root.activeSession.name
                                    color: Theme.textPrimary
                                    elide: Text.ElideRight
                                }

                                Row {
                                    id: sessionControls
                                    anchors.right: parent.right
                                    anchors.rightMargin: Theme.space2
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: Theme.space1
                                    visible: root.sessions.length > 1

                                    ActionButton {
                                        size: "compact"
                                        variant: "ghost"
                                        iconName: "chevron-left"
                                        iconSize: 14
                                        onClicked: root.cycleSession(-1)
                                    }

                                    ActionButton {
                                        size: "compact"
                                        variant: "ghost"
                                        iconName: "chevron-right"
                                        iconSize: 14
                                        onClicked: root.cycleSession(1)
                                    }
                                }
                            }
                        }

                        // Username field
                        Column {
                            width: parent.width
                            spacing: Theme.space1

                            UiText {
                                role: "body"
                                text: Strings.greeterUserLabel
                                color: Theme.textSecondary
                            }

                            TextField {
                                id: userField
                                width: parent.width
                                placeholder: Strings.greeterUserPlaceholder
                                enabled: !root.busy && !root.launching
                                inputItem.KeyNavigation.tab: passwordField.inputItem

                                onAccepted: {
                                    if (passwordField.text.length === 0) {
                                        passwordField.focusInput();
                                    } else {
                                        const pwd = passwordField.text;
                                        passwordField.text = "";
                                        root.submitCredentials(userField.text, pwd);
                                    }
                                }

                                onEscaped: {
                                    passwordField.text = "";
                                    root.resetAuth();
                                }
                            }
                        }

                        // Password field
                        Column {
                            width: parent.width
                            spacing: Theme.space1

                            UiText {
                                role: "body"
                                text: Strings.greeterPasswordLabel
                                color: Theme.textSecondary
                            }

                            TextField {
                                id: passwordField
                                width: parent.width
                                password: !root.echoResponse
                                placeholder: Strings.greeterPasswordPlaceholder
                                error: root.isError && Greetd.available
                                enabled: !root.busy && !root.launching
                                inputItem.KeyNavigation.backtab: userField.inputItem

                                onAccepted: {
                                    const pwd = passwordField.text;
                                    passwordField.text = "";
                                    root.submitCredentials(userField.text, pwd);
                                }

                                onEscaped: {
                                    passwordField.text = "";
                                    root.resetAuth();
                                }
                            }
                        }

                        // Status / semantic error line
                        Row {
                            visible: root.statusMessage.length > 0
                            width: parent.width
                            spacing: 6

                            Icon {
                                visible: root.isError
                                anchors.verticalCenter: parent.verticalCenter
                                name: "alert-circle"
                                size: 14
                                color: Theme.danger
                            }

                            UiText {
                                width: root.isError ? (parent.width - 20) : parent.width
                                role: "body"
                                text: root.statusMessage
                                color: root.isError ? Theme.danger : Theme.textSecondary
                                font.weight: root.isError ? Font.Medium : Font.Normal
                                wrapMode: Text.WordWrap
                            }
                        }

                        // Clean text-only primary CTA (1:1 with LockScreen)
                        ActionButton {
                            width: parent.width
                            size: "large"
                            variant: "primary"
                            text: root.launching
                                ? Strings.greeterLaunching
                                : (root.busy ? Strings.greeterAuthenticating : Strings.greeterSubmit)
                            enabled: !root.busy && !root.launching && Greetd.available
                            onClicked: {
                                const pwd = passwordField.text;
                                passwordField.text = "";
                                root.submitCredentials(userField.text, pwd);
                            }
                        }
                    }
                }
            }
        }
    }
}
