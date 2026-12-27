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
    property bool exiting: false

    signal authFailed()

    // Single-shot timer to let the exit animation finish before quitting the greeter compositor
    Timer {
        id: quitDelayTimer
        interval: Math.max(1, Theme.animPopoverOut)
        repeat: false
        onTriggered: quitCompositorProcess.running = true
    }

    function sanitizeUsername(raw) {
        const value = (raw || "").trim();
        return /^[a-zA-Z_][a-zA-Z0-9_.-]{0,31}$/.test(value) ? value : "";
    }

    FileView {
        id: lastUserFile
        path: "/var/cache/kj-shell/last-user"
        preload: true
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        printErrors: false

        function _syncFromText() {
            const candidate = root.sanitizeUsername(text());
            if (candidate.length > 0) {
                root.rememberedUser = candidate;
            }
        }

        Component.onCompleted: _syncFromText()
        onLoaded: _syncFromText()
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
            if (Theme.motionEnabled && Theme.animPopoverOut > 0) {
                root.exiting = true;
                quitDelayTimer.interval = Theme.animPopoverOut;
                quitDelayTimer.restart();
            } else {
                quitCompositorProcess.running = true;
            }
        }

        function onAuthFailure(message) {
            root.pendingPassword = "";
            root.busy = false;
            root.awaitingResponse = false;
            root.echoResponse = false;
            root.isError = true;
            root.statusMessage = (message && message.length > 0) ? message : Strings.greeterAuthFailed;
            root.authFailed();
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
            root.authFailed();
        }
    }

    SystemClock {
        id: systemClock
        precision: SystemClock.Minutes
    }

    // Sharp native wallpaper on WlrLayer.Background (blur applies only to kj-auth surfaces)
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

                // Entrance animation when greeter mounts (pure opacity + Translate y; zero scale text wobble)
                ParallelAnimation {
                    id: greeterEnterAnim
                    NumberAnimation {
                        target: greeterClockCard; property: "opacity"
                        from: 0.0; to: 1.0
                        duration: Theme.motionLevel === "reduced" ? 110 : 210
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: greeterClockCard; property: "animY"
                        from: 16; to: 0
                        duration: Theme.motionLevel === "reduced" ? 110 : 220
                        easing.type: Easing.OutCubic
                    }
                    SequentialAnimation {
                        PauseAnimation { duration: Theme.motionLevel === "spring" ? 45 : 0 }
                        ParallelAnimation {
                            NumberAnimation {
                                target: loginCard; property: "opacity"
                                from: 0.0; to: 1.0
                                duration: Theme.motionLevel === "reduced" ? 110 : 210
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                target: loginCard; property: "animY"
                                from: 18; to: 0
                                duration: Theme.motionLevel === "reduced" ? 110 : 220
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                // Smooth exit transition before session launch
                ParallelAnimation {
                    id: greeterExitAnim
                    NumberAnimation {
                        target: greeterStack; property: "opacity"
                        to: 0.0; duration: Theme.animPopoverOut; easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: greeterStack; property: "exitY"
                        to: -10; duration: Theme.animPopoverOut; easing.type: Easing.InCubic
                    }
                }

                // Tactile horizontal micro-shake on auth failure
                SequentialAnimation {
                    id: greeterShakeAnim
                    NumberAnimation { target: loginCard; property: "shakeX"; to: -7; duration: 35; easing.type: Easing.OutCubic }
                    NumberAnimation { target: loginCard; property: "shakeX"; to: 7; duration: 40; easing.type: Easing.InOutCubic }
                    NumberAnimation { target: loginCard; property: "shakeX"; to: -4; duration: 35; easing.type: Easing.InOutCubic }
                    NumberAnimation { target: loginCard; property: "shakeX"; to: 4; duration: 35; easing.type: Easing.InOutCubic }
                    NumberAnimation { target: loginCard; property: "shakeX"; to: 0; duration: 35; easing.type: Easing.OutCubic }
                }

                Connections {
                    target: root
                    function onExitingChanged() {
                        if (root.exiting && greeterWindow.isPrimary && Theme.motionEnabled) {
                            greeterEnterAnim.stop();
                            greeterExitAnim.restart();
                        }
                    }
                    function onAuthFailed() {
                        if (greeterWindow.isPrimary && Theme.motionEnabled) {
                            greeterShakeAnim.restart();
                        }
                    }
                }

                Component.onCompleted: {
                    if (!greeterWindow.isPrimary) {
                        return;
                    }
                    if (Theme.motionEnabled) {
                        Qt.callLater(function() {
                            greeterEnterAnim.restart();
                        });
                    } else {
                        greeterClockCard.opacity = 1.0;
                        greeterClockCard.animY = 0;
                        loginCard.opacity = 1.0;
                        loginCard.animY = 0;
                    }
                }

                // Centered vertical stack: crisp architectural clock + Ceramic Coral Bento login card
                Column {
                    id: greeterStack
                    visible: greeterWindow.isPrimary
                    anchors.centerIn: parent
                    spacing: Theme.space4

                    property real exitY: 0
                    transform: Translate { y: greeterStack.exitY }

                    // Minimal Ceramic clock pill (tabular HH:MM + subtle Coral divider + localized date)
                    Rectangle {
                        id: greeterClockCard
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Theme.authCardWidth
                        height: clockCol.implicitHeight + 22
                        radius: Theme.radiusPanel
                        color: Theme.railBg
                        border.width: Theme.borderWidth
                        border.color: Theme.borderFrosted

                        property real animY: Theme.motionEnabled ? 16 : 0
                        opacity: Theme.motionEnabled ? 0.0 : 1.0
                        transform: Translate { y: greeterClockCard.animY }

                        Column {
                            id: clockCol
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Strings.formatTime(systemClock.date, true)
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: 48
                                font.weight: Font.Light
                                font.letterSpacing: -1.5
                                font.features: ({ "tnum": 1 })
                                renderType: Theme.fontRenderType
                            }

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 7

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 5
                                    height: 5
                                    radius: 2.5
                                    color: Theme.accent
                                }

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "caption"
                                    font.weight: Font.Medium
                                    text: Strings.formatShortDate(systemClock.date).toUpperCase()
                                    color: Theme.textSecondary
                                }
                            }
                        }
                    }

                    // Ceramic Coral Bento auth shell (matches ControlCenterPopover & SettingsWindow)
                    Rectangle {
                        id: loginCard
                        width: Theme.authCardWidth
                        height: innerAuthCard.implicitHeight + (Theme.bentoPadding * 2)
                        radius: Theme.radiusPanel
                        color: Theme.railBg
                        border.width: Theme.borderWidth
                        border.color: Theme.borderFrosted

                        property real animY: Theme.motionEnabled ? 18 : 0
                        property real shakeX: 0
                        opacity: Theme.motionEnabled ? 0.0 : 1.0
                        transform: Translate { x: loginCard.shakeX; y: loginCard.animY }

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
                                Qt.callLater(function() {
                                    if (root.rememberedUser.length > 0) {
                                        loginCard.applyRememberedUser();
                                    } else {
                                        userField.focusInput();
                                    }
                                });
                            }
                        }

                        Connections {
                            target: root
                            function onRememberedUserChanged() {
                                loginCard.applyRememberedUser();
                            }
                        }

                        BentoCard {
                            id: innerAuthCard
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: Theme.bentoPadding
                            pad: Theme.space4
                            spacing: Theme.space3

                            // Card header: kj-logo + title + compact Wayland session pill
                            Item {
                                width: parent.width
                                height: 24

                                Row {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: Theme.space2

                                    Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: "kj-logo"
                                        size: 16
                                        color: Theme.accent
                                    }

                                    UiText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        role: "title"
                                        font.weight: Font.DemiBold
                                        text: Strings.greeterTitle
                                        color: Theme.textPrimary
                                    }
                                }

                                // Compact session selector pill
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 24
                                    implicitWidth: sessRow.implicitWidth + 12
                                    radius: Theme.bentoRowRadius
                                    color: Theme.surfaceSecondary
                                    border.width: Theme.borderWidth
                                    border.color: Theme.borderHairline

                                    StateOverlay {
                                        hovered: root.sessions.length > 1 && sessMouse.containsMouse
                                        pressed: root.sessions.length > 1 && sessMouse.pressed
                                    }

                                    Row {
                                        id: sessRow
                                        anchors.centerIn: parent
                                        spacing: 4

                                        UiText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            role: "micro"
                                            font.weight: Font.Medium
                                            text: root.activeSession.name
                                            color: Theme.textSecondary
                                        }

                                        Icon {
                                            visible: root.sessions.length > 1
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: "chevron-right"
                                            size: 11
                                            color: Theme.textMuted
                                        }
                                    }

                                    MouseArea {
                                        id: sessMouse
                                        anchors.fill: parent
                                        enabled: root.sessions.length > 1
                                        hoverEnabled: true
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: root.cycleSession(1)
                                    }
                                }
                            }

                            Rectangle {
                                width: parent.width
                                height: Theme.borderWidth
                                color: Theme.borderHairline
                            }

                            // Username field
                            Column {
                                width: parent.width
                                spacing: Theme.space1

                                UiText {
                                    role: "caption"
                                    font.weight: Font.Medium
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
                                    role: "caption"
                                    font.weight: Font.Medium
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

                            // Semantic inline error / status banner
                            Rectangle {
                                visible: root.statusMessage.length > 0
                                width: parent.width
                                implicitHeight: statusRow.implicitHeight + 12
                                radius: Theme.radiusControl
                                color: root.isError ? Theme.dangerSubtle : Theme.surfaceSecondary
                                border.width: Theme.borderWidth
                                border.color: root.isError ? Theme.dangerBorder : Theme.borderHairline

                                Row {
                                    id: statusRow
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.margins: 8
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
                                        role: "caption"
                                        text: root.statusMessage
                                        color: root.isError ? Theme.danger : Theme.textSecondary
                                        font.weight: root.isError ? Font.Medium : Font.Normal
                                        wrapMode: Text.WordWrap
                                    }
                                }
                            }

                            // Primary Coral CTA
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
}
