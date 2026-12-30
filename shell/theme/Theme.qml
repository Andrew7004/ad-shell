pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    // Active theme variant: "light" | "dark"
    property string mode: "light"
    readonly property bool isDark: mode === "dark"

    readonly property url defaultWallpaper: isDark
        ? Qt.resolvedUrl("../assets/wallpapers/Glass_Clean_Dark_QHD.png")
        : Qt.resolvedUrl("../assets/wallpapers/Glass_Clean_Light_QHD.png")

    // User-picked wallpaper (absolute path, set by SettingsService). Empty = bundled light/dark default.
    property string customWallpaper: ""
    // Set by WallpaperLayer when the custom image cannot be decoded (moved/deleted): fall back to the default
    property bool customWallpaperBroken: false
    readonly property url wallpaper: (customWallpaper.length > 0 && !customWallpaperBroken)
        ? root.fileUrl(customWallpaper)
        : defaultWallpaper

    function fileUrl(path) {
        // encodeURI leaves '#' and '?' alone, which would end the path early
        return "file://" + encodeURI(path).replace(/#/g, "%23").replace(/\?/g, "%3F");
    }

    function setCustomWallpaper(path) {
        customWallpaperBroken = false;
        customWallpaper = path || "";
    }

    // ========================================================================
    // Wallpaper accent: tint the accent with the wallpaper's dominant color.
    // Only for a custom wallpaper; the bundled defaults keep Coral.
    // ColorQuantizer works off the GUI thread and only when the source changes.
    // ========================================================================
    property bool accentFromWallpaper: true
    property bool barTintFromWallpaper: true
    readonly property bool _wallpaperAnalysisOk: customWallpaper.length > 0 && !customWallpaperBroken
    readonly property bool _wallpaperAccentActive: accentFromWallpaper && _wallpaperAnalysisOk
    readonly property bool _wallpaperBarTintActive: barTintFromWallpaper && _wallpaperAnalysisOk

    property ColorQuantizer wallpaperQuantizer: ColorQuantizer {
        source: (root._wallpaperAccentActive || root._wallpaperBarTintActive) ? root.wallpaper : ""
        depth: 7            // 128 equal-population buckets: small bright areas get their own
        rescaleSize: 128
    }

    // Accent chosen by hand among the wallpaper's colors: { path, hue, sat }, or null for the
    // automatic one. It only applies while that wallpaper is set.
    property var wallpaperAccentManual: null
    readonly property bool wallpaperAccentIsManual: _wallpaperAccentActive && wallpaperAccentManual !== null
        && wallpaperAccentManual.path === customWallpaper

    readonly property var _wallpaperPick: {
        if (!_wallpaperAccentActive) {
            return null;
        }
        if (wallpaperAccentIsManual) {
            return { hue: wallpaperAccentManual.hue, sat: wallpaperAccentManual.sat };
        }
        return _wallpaperAnalysis ? _wallpaperAnalysis.auto : null;
    }

    // Colors of the wallpaper offered as accents: [{ hue, sat, color }], the automatic one first
    readonly property var wallpaperAccentChoices: {
        const a = _wallpaperAnalysis;
        if (!a) {
            return [];
        }
        return a.choices.map(p => ({ hue: p.hue, sat: p.sat, color: accentForWallpaperColor(p.hue, p.sat) }));
    }
    readonly property color wallpaperAutoAccent: (_wallpaperAnalysis && _wallpaperAnalysis.auto)
        ? accentForWallpaperColor(_wallpaperAnalysis.auto.hue, _wallpaperAnalysis.auto.sat)
        : (isDark ? "#E55347" : "#DC4538")

    // Same visual weight as Coral: some of the color's own saturation (dusty pink stays muted),
    // lightness per mode
    function accentForWallpaperColor(hue, sat) {
        return Qt.hsla(Math.max(0, hue), Math.max(0.5, Math.min(0.8, sat * 1.4)), isDark ? 0.6 : 0.5, 1);
    }

    // { auto: { hue, sat } | null, choices: [{ hue, sat }] }, or null when there is nothing to use
    readonly property var _wallpaperAnalysis: {
        if (!_wallpaperAccentActive) {
            return null;
        }
        const list = wallpaperQuantizer.colors || [];
        const n = 24;           // 15° hue bins, smoothed over neighbours (circular)
        const score = [];
        const count = [];
        const best = [];
        for (let i = 0; i < n; ++i) {
            score.push(0);
            count.push(0);
            best.push(null);
        }
        let total = 0;
        for (let i = 0; i < list.length; ++i) {
            const c = list[i];
            const sat = c.hslSaturation;
            const l = c.hslLightness;
            if (c.hslHue < 0 || sat < 0.1) {
                continue;
            }
            const b = Math.min(n - 1, Math.floor(c.hslHue * n));
            count[b] += 1;  // area: every bucket holds about the same number of pixels
            if (sat < 0.15 || l < 0.1 || l > 0.95) {
                continue;
            }
            // How visible the color is: dark shades count little, mid tones count fully
            const lf = l < 0.5 ? (l - 0.1) / 0.4 : (l <= 0.85 ? 1 : (0.95 - l) / 0.1);
            const w = sat * lf;
            score[b] += w;
            total += w;
            if (l >= 0.2 && (!best[b] || w > best[b].w)) {
                best[b] = { c: c, w: w };
            }
        }
        if (list.length === 0 || total < 0.6) {
            return null;
        }
        const win = function(arr, i) {
            return arr[(i + n - 1) % n] + arr[i] + arr[(i + 1) % n];
        };
        const dist = function(a, b) {
            const d = Math.abs(a - b) % n;
            return Math.min(d, n - d);
        };
        // The background: the hue covering the most area
        let bg = 0;
        for (let i = 1; i < n; ++i) {
            if (win(count, i) > win(count, bg)) {
                bg = i;
            }
        }
        let top = 0;
        for (let i = 1; i < n; ++i) {
            if (win(score, i) > win(score, top)) {
                top = i;
            }
        }
        // An accent is a hue that stands out from the background: when a clearly different
        // hue is almost as visible as the background's, it wins (pink shapes on dark teal)
        if (dist(top, bg) <= 2) {
            let alt = -1;
            for (let i = 0; i < n; ++i) {
                if (dist(i, bg) >= 4 && (alt < 0 || win(score, i) > win(score, alt))) {
                    alt = i;
                }
            }
            if (alt >= 0 && win(score, alt) >= 0.5 * win(score, top)) {
                top = alt;
            }
        }
        // Most visible color around a hue bin
        const around = function(i) {
            let pick = null;
            for (const j of [(i + n - 1) % n, i, (i + 1) % n]) {
                if (best[j] && (!pick || best[j].w > pick.w)) {
                    pick = best[j];
                }
            }
            return pick ? { hue: pick.c.hslHue, sat: pick.c.hslSaturation } : null;
        };
        const auto = around(top);
        // Choices: the automatic color, then other hues that show up enough, at least 30° apart
        const choices = auto ? [auto] : [];
        const used = auto ? [top] : [];
        const order = [];
        for (let i = 0; i < n; ++i) {
            order.push(i);
        }
        order.sort((a, b) => win(score, b) - win(score, a) || a - b);
        for (let k = 0; k < order.length && choices.length < 7; ++k) {
            const i = order[k];
            if (win(score, i) < 0.04 * total || !best[i]) {
                continue;
            }
            if (used.some(u => dist(u, i) < 2)) {
                continue;
            }
            const c = around(i);
            if (c) {
                used.push(i);
                choices.push(c);
            }
        }
        return { auto: auto, choices: choices };
    }
    // Hue (0..1) of the accent color, or -1 when the wallpaper is near grayscale
    readonly property real wallpaperHue: _wallpaperPick ? _wallpaperPick.hue : -1
    readonly property bool _useWallpaperAccent: wallpaperHue >= 0

    // Hue (0..1) covering most of the wallpaper (its overall tone), or -1 when it is near gray.
    // Tints the top bar slightly so it sits with the wallpaper.
    readonly property real wallpaperToneHue: {
        if (!_wallpaperBarTintActive) {
            return -1;
        }
        const list = wallpaperQuantizer.colors || [];
        if (list.length === 0) {
            return -1;
        }
        const n = 24;
        const count = [];
        const hueSum = [];
        for (let i = 0; i < n; ++i) {
            count.push(0);
            hueSum.push(0);
        }
        for (let i = 0; i < list.length; ++i) {
            const c = list[i];
            // Near-black shades carry noisy hues: leave them out
            if (c.hslHue < 0 || c.hslSaturation < 0.12 || c.hslLightness < 0.06 || c.hslLightness > 0.97) {
                continue;
            }
            const b = Math.min(n - 1, Math.floor(c.hslHue * n));
            count[b] += 1;
            hueSum[b] += c.hslHue;
        }
        let top = 0;
        let topCount = -1;
        for (let i = 0; i < n; ++i) {
            const w = count[(i + n - 1) % n] + count[i] + count[(i + 1) % n];
            if (w > topCount) {
                topCount = w;
                top = i;
            }
        }
        // Too little color to call it a tone: keep the bar neutral
        if (topCount < list.length * 0.08) {
            return -1;
        }
        // Average over the winning window; hues near 0/1 are unwrapped around its center
        let sum = 0;
        for (const i of [(top + n - 1) % n, top, (top + 1) % n]) {
            let h = count[i] > 0 ? hueSum[i] / count[i] : 0;
            if (h - (top + 0.5) / n > 0.5) {
                h -= 1;
            } else if ((top + 0.5) / n - h > 0.5) {
                h += 1;
            }
            sum += h * count[i];
        }
        const hue = sum / topCount;
        return hue - Math.floor(hue);
    }
    readonly property bool _useBarTint: wallpaperToneHue >= 0

    readonly property color _wallpaperAccent: _wallpaperPick
        ? accentForWallpaperColor(_wallpaperPick.hue, _wallpaperPick.sat)
        : accentForWallpaperColor(0, 0.5)

    readonly property string configDir: (Quickshell.env("HOME") || "") + "/.config/kj-shell"
    readonly property string themeFilePath: configDir + "/theme"
    readonly property string sharedThemeFilePath: "/var/cache/kj-shell/theme"
    property bool _userThemeLoaded: false

    // Umbriel compositor window border colors (#RRGGBBAA), synced live via native IPC

    property FileView themeFile: FileView {
        path: root.themeFilePath
        preload: true
        blockWrites: true
        atomicWrites: true
        printErrors: false

        onLoaded: {
            const saved = (text() || "").trim().toLowerCase();
            if (saved === "light" || saved === "dark") {
                root._userThemeLoaded = true;
                root.mode = saved;
            }
        }
    }

    // Shared theme state for greetd (written in-place by desktop user, read by greeter)
    property FileView sharedThemeFile: FileView {
        path: root.sharedThemeFilePath
        preload: true
        blockWrites: true
        atomicWrites: false
        printErrors: false

        onLoaded: {
            if (root._userThemeLoaded) {
                return;
            }
            const saved = (text() || "").trim().toLowerCase();
            if (saved === "light" || saved === "dark") {
                root.mode = saved;
            }
        }
    }

    property Process ensureDirProcess: Process {
        command: ["mkdir", "-p", root.configDir]
        onExited: function(exitCode) {
            if (exitCode === 0) {
                root.themeFile.setText(root.mode + "\n");
            }
            root.sharedThemeFile.setText(root.mode + "\n");
        }
    }

    readonly property string themeSyncPath: {
        const base = (Quickshell.env("KJ_SCRIPTS_DIR") || "").trim()
            || ((Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config")) + "/kj-shell/scripts");
        return base + "/kj-theme-sync";
    }

    property Process umbrielChromeProcess: Process {}

    function syncUmbrielBorders() {
        if (umbrielChromeProcess.running) {
            umbrielChromeProcess.running = false;
        }
        umbrielChromeProcess.command = [
            root.themeSyncPath, "sync-umbriel", "--mode", root.mode
        ];
        umbrielChromeProcess.running = true;
    }

    onIsDarkChanged: syncUmbrielBorders()
    Component.onCompleted: syncUmbrielBorders()

    function setMode(nextMode) {
        if (nextMode !== "light" && nextMode !== "dark") {
            return;
        }
        if (mode === nextMode) {
            return;
        }
        mode = nextMode;
        if (Quickshell.env("HOME")) {
            ensureDirProcess.running = true;
        }
    }

    function toggleMode() {
        setMode(isDark ? "light" : "dark");
    }

    // Ceramic Coral neutral monochrome palette (0% blue tint)
    readonly property color gray50: "#FFFFFF"
    readonly property color gray100: "#F7F7F7"
    readonly property color gray200: "#E8E8E8"
    readonly property color gray300: "#D6D6D6"
    readonly property color gray400: "#A0A0A0"
    readonly property color gray500: "#858585"
    readonly property color gray600: "#595959"
    readonly property color gray700: "#252525"
    readonly property color gray800: "#141414"

    // Surgical Industrial Coral accent (switches, sliders, progress bars, 3px sidebar marker, recording)
    // (or the wallpaper's dominant hue, see _wallpaperAccent)
    readonly property color accent: _useWallpaperAccent ? _wallpaperAccent : (isDark ? "#E55347" : "#DC4538")
    readonly property color accentHover: _useWallpaperAccent
        ? (isDark ? Qt.lighter(_wallpaperAccent, 1.12) : Qt.darker(_wallpaperAccent, 1.1))
        : (isDark ? "#EE675C" : "#C9392C")
    readonly property color accentSubtle: Qt.rgba(accent.r, accent.g, accent.b, isDark ? 0.16 : 0.11)
    readonly property color accentBorder: Qt.rgba(accent.r, accent.g, accent.b, isDark ? 0.34 : 0.28)
    // White on the accent unless the accent is light (yellow/green/cyan hues)
    readonly property color textOnAccent: (0.2126 * accent.r + 0.7152 * accent.g + 0.0722 * accent.b) > 0.5
        ? "#141414" : "#FFFFFF"

    // Neutral Ceramic surfaces (opaque windows; soft-blur translucent popovers)
    readonly property color surfaceBase: isDark ? "#141414" : "#E8E8E8"
    readonly property color surfacePrimary: isDark ? "#1A1A1A" : "#F7F7F7"
    readonly property color surfaceCard: isDark ? "#1A1A1A" : "#FFFFFF"
    readonly property color surfaceTrack: _useBarTint ? _tone(0.3, 0.05, 0.36, 0.86, 1) : (isDark ? "#111111" : "#E2E2E2")

    // Wallpaper tone ("Interface tinted by wallpaper"): the same hue at a given saturation and
    // lightness, picked per mode (light mode gets more saturation so the tint stays visible)
    function _tone(satDark, lightDark, satLight, lightLight, alpha) {
        return Qt.hsla(wallpaperToneHue, isDark ? satDark : satLight, isDark ? lightDark : lightLight, alpha);
    }

    readonly property color canvasBg: isDark ? "#141414" : "#F7F7F7"
    // Frosted effect ("barFrosted", on by default): shell windows, menus and the launcher get
    // translucent backgrounds over the compositor blur (kj-* layer rules, org.quickshell window rule)
    readonly property real _frostWindowAlpha: barFrosted ? 0.72 : 1
    readonly property real _frostCardAlpha: barFrosted ? 0.62 : 1
    readonly property real _frostPanelAlpha: barFrosted ? 0.72 : (isDark ? 0.88 : 0.86)
    readonly property real _frostLauncherAlpha: barFrosted ? 0.74 : 0.92

    readonly property color surfaceFrosted: _useBarTint
        ? _tone(0.2, 0.11, 0.45, 0.975, _frostLauncherAlpha)
        : (isDark
            ? Qt.rgba(26 / 255, 26 / 255, 26 / 255, _frostLauncherAlpha)
            : Qt.rgba(247 / 255, 247 / 255, 247 / 255, _frostLauncherAlpha))

    // Level 1 — Translucent outer shell for popovers & Alt+Tab (soft compositor blur)
    readonly property color railBg: _useBarTint
        ? _tone(0.28, 0.085, 0.38, 0.905, _frostPanelAlpha)
        : (isDark
            ? Qt.rgba(20 / 255, 20 / 255, 20 / 255, _frostPanelAlpha)
            : Qt.rgba(232 / 255, 232 / 255, 232 / 255, _frostPanelAlpha))
    // 100% opaque ceramic window chrome (zero background text bleed in SettingsWindow / FilesWindow)
    readonly property color windowBezelBg: _useBarTint
        ? _tone(0.28, 0.085, 0.38, 0.905, _frostWindowAlpha)
        : Qt.rgba(surfaceBase.r, surfaceBase.g, surfaceBase.b, _frostWindowAlpha)
    readonly property color windowBezelBorder: isDark
        ? Qt.rgba(1.0, 1.0, 1.0, 0.09)
        : Qt.rgba(0.0, 0.0, 0.0, 0.12)
    readonly property color windowTitlePillBg: (isDark && barFrosted) ? _frostInsetDark : (_useBarTint ? surfaceSecondary : (isDark ? "#1A1A1A" : "#FFFFFF"))
    readonly property color windowControlFg: textSecondary
    // TopBar rail. With a custom wallpaper the rail and its modules take a faint shade of the
    // wallpaper's tone. Frosted (default): translucent over the compositor blur (kj-bar layer rule),
    // like a frosted-glass taskbar; otherwise near-opaque. Dark mode keeps more opacity: a dark tint
    // over a light wallpaper otherwise washes out to a pale grey.
    property bool barFrosted: true
    readonly property real _barRailAlpha: barFrosted ? (isDark ? 0.74 : 0.4) : 0.96
    readonly property color barRailBg: _useBarTint
        ? _tone(0.28, 0.085, 0.38, 0.905, _barRailAlpha)
        : (isDark
            ? Qt.rgba(20 / 255, 20 / 255, 20 / 255, _barRailAlpha)
            : Qt.rgba(232 / 255, 232 / 255, 232 / 255, _barRailAlpha))
    // Same faint tone for the Files window: bezel and cards
    readonly property color toneWindowBg: windowBezelBg
    readonly property color toneCardBg: railModuleBg
    // Menus and dialogs floating inside a window: nothing is blurred behind them there,
    // so they stay (nearly) opaque even with the frosted effect on
    readonly property color toneMenuBg: Qt.rgba(railModuleBg.r, railModuleBg.g, railModuleBg.b, 0.98)
    // Translucent panels (app launcher) on the same tone
    readonly property color toneFrostedBg: surfaceFrosted
    // Inset controls on toned surfaces (path bar, search, title pill, active row): same hue, darker
    // Dark + frosted: title pills, fields and selected rows on the window glass. 66% of the bar
    // rail tone over the lighter window glass shows the same colour as the date capsule
    // (measured on screen against it).
    readonly property color _frostInsetDark: Qt.rgba(barRailBg.r, barRailBg.g, barRailBg.b, 0.66)
    readonly property color toneInsetBg: (isDark && barFrosted) ? _frostInsetDark : surfaceSecondary
    readonly property color toneTitlePillBg: windowTitlePillBg
    readonly property color toneActiveBg: _useBarTint ? toneInsetBg : surfaceActive
    // Top bar pills (active workspace, focused window, open menus) on the toned bar
    // Pills inside a bar island already sit on the rail tone: in dark frosted mode 42% more of it
    // shows the clock capsule's colour (measured on screen against it)
    readonly property color _frostBarPillDark: Qt.rgba(barRailBg.r, barRailBg.g, barRailBg.b, 0.42)
    readonly property bool _barPillsSeeThrough: isDark && barFrosted
    readonly property color toneBarActiveBg: _barPillsSeeThrough ? _frostBarPillDark : (_useBarTint ? toneInsetBg : barActiveBg)
    readonly property color toneBarSurfaceActive: _barPillsSeeThrough ? _frostBarPillDark : (_useBarTint ? toneInsetBg : surfaceActive)
    readonly property color toneBarSecondary: _barPillsSeeThrough ? _frostBarPillDark : (_useBarTint ? toneInsetBg : surfaceSecondary)
    readonly property color barModuleBg: barFrosted
        ? Qt.rgba(railModuleBg.r, railModuleBg.g, railModuleBg.b, isDark ? 0.62 : 0.38)
        : railModuleBg

    // Level 2 — Elevated Bento cards & modules (tonal separation, no heavy nested borders)
    readonly property color railModuleBg: _useBarTint
        ? _tone(0.2, 0.11, 0.45, 0.975, _frostCardAlpha)
        : (isDark ? Qt.rgba(26 / 255, 26 / 255, 26 / 255, _frostCardAlpha) : Qt.rgba(1, 1, 1, _frostCardAlpha))
    readonly property color railModuleBorder: borderHairline
    readonly property color borderHairline: isDark
        ? Qt.rgba(1.0, 1.0, 1.0, 0.065)
        : Qt.rgba(0.0, 0.0, 0.0, 0.075)
    readonly property color cardTopHighlight: isDark
        ? Qt.rgba(1.0, 1.0, 1.0, 0.05)
        : Qt.rgba(1.0, 1.0, 1.0, 0.70)

    // Level 3 — Subtle inner control surfaces & inputs
    // Toned: same hue, darker than the cards (inset wells)
    readonly property color surfaceSecondary: _useBarTint ? _tone(0.3, 0.065, 0.36, 0.885, 1) : (isDark ? "#1F1F1F" : "#EFEFEF")

    // Level 4 — Physical light-consistent interaction tokens (zero RGB-to-black flash)
    readonly property color stateTint: isDark ? "#FFFFFF" : "#161616"
    readonly property real stateHoverOpacity: isDark ? 0.08 : 0.06
    readonly property real statePressOpacity: isDark ? 0.14 : 0.11
    readonly property real stateActiveHoverOpacity: 0.08
    readonly property real stateActivePressOpacity: 0.14

    readonly property color captureVeil: Qt.rgba(20 / 255, 20 / 255, 20 / 255, 0.55)
    readonly property color surfaceHover: _useBarTint ? _tone(0.2, 0.15, 0.36, 0.9, 1) : (isDark ? "#2C2C2C" : "#E4E4E4")
    // Ceramic active surface: neutral elevated #252525 in Dark, crisp white #FFFFFF in Light (zero heavy #181818 blocks)
    readonly property color surfaceActive: _useBarTint ? _tone(0.25, 0.16, 0.5, 0.99, 1) : (isDark ? "#252525" : "#FFFFFF")
    readonly property color borderActive: isDark
        ? Qt.rgba(1.0, 1.0, 1.0, 0.13)
        : "#DCDCDC"
    // Tactile ceramic active pill specifically for TopBar islands & buttons
    readonly property color barActiveBg: isDark ? "#252525" : "#E5E5E5"
    readonly property color barActiveBorder: isDark
        ? Qt.rgba(1.0, 1.0, 1.0, 0.13)
        : "#D4D4D4"
    readonly property color iconBadgeIdleBg: isDark ? "#262626" : "#E6E6E6"

    // Crisp neutral borders (0% blue)
    readonly property color borderSubtle: isDark
        ? Qt.rgba(1.0, 1.0, 1.0, 0.085)
        : Qt.rgba(0.0, 0.0, 0.0, 0.085)
    readonly property color borderHover: isDark
        ? Qt.rgba(1.0, 1.0, 1.0, 0.18)
        : Qt.rgba(0.0, 0.0, 0.0, 0.18)
    readonly property color borderFrosted: isDark
        ? Qt.rgba(1.0, 1.0, 1.0, 0.10)
        : Qt.rgba(0.0, 0.0, 0.0, 0.13)
    readonly property color borderStrong: isDark ? "#3A3A3A" : "#C4C4C4"

    // Semantic text tokens
    // Light mode: soft gray-black instead of near-black, so text does not stand out too much
    readonly property color textPrimary: isDark ? "#F2F2F2" : "#3D3D3D"
    readonly property color textSecondary: isDark ? "#A0A0A0" : "#595959"
    readonly property color textMuted: isDark ? "#6E6E6E" : "#858585"
    readonly property color textOnActive: isDark ? "#F2F2F2" : "#3D3D3D"
    readonly property color textOnActiveMuted: isDark ? "#A0A0A0" : "#595959"
    readonly property color barTextPrimary: textPrimary
    readonly property color barTextOnActive: textOnActive

    // Controlled semantic signage roles (error / warning)
    readonly property color danger: isDark ? "#F06565" : "#C92A2A"
    readonly property color dangerSubtle: isDark
        ? Qt.rgba(61 / 255, 36 / 255, 38 / 255, 0.90)
        : Qt.rgba(252 / 255, 236 / 255, 236 / 255, 0.90)
    readonly property color dangerBorder: isDark ? "#7A3538" : "#E59999"

    readonly property color warning: isDark ? "#F59F00" : "#C26D1F"
    readonly property color warningSubtle: isDark
        ? Qt.rgba(61 / 255, 49 / 255, 30 / 255, 0.90)
        : Qt.rgba(253 / 255, 243 / 255, 231 / 255, 0.90)
    readonly property color warningBorder: isDark ? "#7A5D24" : "#E6B88A"

    readonly property color success: isDark ? "#52C98A" : "#1F7A4C"
    readonly property color switchTrackOff: isDark ? "#2C2C2C" : "#D4D4D4"
    readonly property color successSubtle: isDark
        ? Qt.rgba(82 / 255, 201 / 255, 138 / 255, 0.13)
        : Qt.rgba(31 / 255, 122 / 255, 76 / 255, 0.10)
    readonly property color successBorder: isDark
        ? Qt.rgba(82 / 255, 201 / 255, 138 / 255, 0.28)
        : Qt.rgba(31 / 255, 122 / 255, 76 / 255, 0.24)

    // Calibrated atmospheric bicolor tokens (exclusively for WeatherIcon.qml)
    readonly property color weatherSun: isDark ? "#F59F00" : "#E67700"
    readonly property color weatherSunFill: isDark
        ? Qt.rgba(245 / 255, 159 / 255, 0, 0.22)
        : Qt.rgba(245 / 255, 159 / 255, 0, 0.18)
    readonly property color weatherCloud: isDark ? "#DCDCDC" : "#525252"
    readonly property color weatherCloudFill: isDark
        ? Qt.rgba(220 / 255, 220 / 255, 220 / 255, 0.16)
        : Qt.rgba(82 / 255, 82 / 255, 82 / 255, 0.14)
    readonly property color weatherRain: isDark ? "#74C0FC" : "#1C7ED6"
    readonly property color weatherBolt: isDark ? "#FFD43B" : "#E67700"
    readonly property color weatherMoon: isDark ? "#91A7FF" : "#4C6EF5"
    readonly property color weatherMoonFill: isDark
        ? Qt.rgba(145 / 255, 167 / 255, 255 / 255, 0.20)
        : Qt.rgba(76 / 255, 110 / 255, 245 / 255, 0.16)

    // Spatial scale (multiples of 4px)
    readonly property int space1: 4
    readonly property int space2: 8
    readonly property int space3: 12
    readonly property int space4: 16
    readonly property int space6: 24

    // Modular shell geometry (40px single-line 3-island rail, formula-derived concentric radii & dynamic offsets)
    readonly property int barHeight: 44
    readonly property int barTopMargin: 8
    readonly property int barSideMargin: 14
    readonly property int barRailPadding: 6
    readonly property int barModuleHeight: barHeight - (barRailPadding * 2)          // 32
    readonly property int barModuleInnerPad: 3
    readonly property int barControlHeight: barModuleHeight - (barModuleInnerPad * 2) // 26
    readonly property int popoverTopOffset: barTopMargin + barHeight + space2        // 60
    readonly property int radiusRail: 16
    readonly property int radiusIsland: 14
    readonly property int radiusRailModule: radiusRail - barRailPadding              // 10
    readonly property int radiusRailControl: 6
    readonly property int radiusPanel: 16
    readonly property int bentoPadding: 6
    readonly property int bentoSpacing: 6
    readonly property int bentoCardRadius: radiusPanel - bentoPadding                // 10
    readonly property int bentoCardPadding: 8
    readonly property int bentoCardCompactPadding: 6
    readonly property int bentoRowRadius: 6                                          // 10 - 4
    readonly property int popoverControlCenterWidth: 304
    readonly property int radiusControl: 8
    readonly property int radiusSm: 6
    readonly property int barRadius: radiusControl
    readonly property int launcherWidth: 460
    readonly property int launcherMaxListHeight: 360
    readonly property int authCardWidth: 380
    readonly property int borderWidth: 1

    // Motion tokens (calibrated for high-refresh Wayland displays; 0 idle cost)
    // Scale multiplier: 1.6 (Slow) -> 1.25 (Relaxed) -> 1.0 (Normal) -> 0.6 (Fast) -> 0.0 (Instant)
    property real motionScale: 1.0
    readonly property string motionLevel: motionScale <= 0.01 ? "off" : (motionScale <= 0.65 ? "reduced" : "spring")
    readonly property bool motionEnabled: motionScale > 0.01

    function setAnimationSpeed(scaleVal) {
        const clamped = Math.max(0.0, Math.min(2.0, Number(scaleVal)));
        if (!isNaN(clamped)) {
            motionScale = clamped;
        }
    }

    function setMotionLevel(level) {
        if (level === "off") {
            motionScale = 0.0;
        } else if (level === "reduced") {
            motionScale = 0.6;
        } else if (level === "spring") {
            motionScale = 1.0;
        }
    }

    readonly property int animFast: Math.round(100 * motionScale)
    readonly property int animPopoverIn: Math.round(170 * motionScale)
    readonly property int animPopoverOut: Math.round(110 * motionScale)
    readonly property int animTheme: Math.round(160 * motionScale)
    readonly property int animOpacityIn: Math.round(120 * motionScale)
    readonly property int animOsd: Math.round(140 * motionScale)
    readonly property int animDrawerIn: Math.round(260 * motionScale)
    readonly property int animDrawerOut: Math.round(140 * motionScale)
    readonly property int animViewPush: Math.round(200 * motionScale)
    readonly property int animViewPop: Math.round(170 * motionScale)
    readonly property int animTabSwitch: Math.round(150 * motionScale)
    readonly property int animInlineSwap: Math.round(145 * motionScale)
    readonly property int animPillSlide: Math.round(175 * motionScale)
    readonly property int animPress: Math.round(85 * motionScale)
    readonly property int animThumb: Math.round(120 * motionScale)
    readonly property real pressScaleButton: motionEnabled ? 0.975 : 1.0
    readonly property real pressScaleCard: motionEnabled ? 0.988 : 1.0
    readonly property int animPushDistance: motionEnabled ? 24 : 0
    readonly property int animDepthRetreat: motionEnabled ? 14 : 0
    readonly property int animTabSlide: motionEnabled ? 10 : 0
    readonly property int animSpringEasing: motionEnabled ? Easing.OutBack : Easing.OutCubic
    readonly property real animSpringOvershoot: motionEnabled ? 0.65 : 0.0
    readonly property real animDrawerOvershoot: motionEnabled ? 0.9 : 0.0
    readonly property real animBlurOpacityFloor: 0.42

    // Formal typography scale (reactive via SettingsService, integer-rounded for crisp 1:1 QHD)
    property string fontFamily: "Inter Variable"
    property string monoFontFamily: "JetBrains Mono"
    property real fontScale: 1.0 // Derived from uiFontSize / 12.0 for legacy consumers
    property int uiFontSize: 12       // 9..18 px (body; micro/caption derived proportionally)
    property int titleFontSize: 13    // 10..20 px (titles, TopBar, headers)
    property int monoFontSize: 12     // 9..18 px (monospace text, shortcuts, GTK/Qt fixed)
    property int displayFontSize: 36  // 28..52 px (hero clock & display numbers)
    property string fontRendering: "native" // "native" | "qt"
    readonly property int fontRenderType: fontRendering === "qt" ? Text.QtRendering : Text.NativeRendering

    function setTypography(uiFont, monoFont, scale, rendering, uiSize, titleSize, monoSize, displaySize) {
        if (uiFont && uiFont.length > 0) {
            fontFamily = uiFont;
        }
        if (monoFont && monoFont.length > 0) {
            monoFontFamily = monoFont;
        }
        if (typeof uiSize === "number" && uiSize >= 9 && uiSize <= 18) {
            uiFontSize = Math.round(uiSize);
            fontScale = uiFontSize / 12.0;
        } else if (typeof scale === "number" && scale >= 0.75 && scale <= 1.5) {
            fontScale = scale;
            uiFontSize = Math.max(9, Math.min(18, Math.round(12 * scale)));
        }
        if (typeof titleSize === "number" && titleSize >= 10 && titleSize <= 20) {
            titleFontSize = Math.round(titleSize);
        }
        if (typeof monoSize === "number" && monoSize >= 9 && monoSize <= 18) {
            monoFontSize = Math.round(monoSize);
        }
        if (typeof displaySize === "number" && displaySize >= 28 && displaySize <= 52) {
            displayFontSize = Math.round(displaySize);
        }
        if (rendering === "native" || rendering === "qt") {
            fontRendering = rendering;
        }
    }

    readonly property real fontSizeMicro: Math.max(8, Math.round(uiFontSize - 1.5))
    readonly property real fontSizeCaption: Math.max(9, Math.round(uiFontSize - 0.5))
    readonly property real fontSizeBody: uiFontSize
    readonly property real fontSizeTitle: titleFontSize
    readonly property real fontSizeDisplay: displayFontSize

    // Integer pixel sizes for TextInput / legacy bindings
    readonly property int fontSizeXs: Math.max(9, uiFontSize - 1)
    readonly property int fontSizeSm: uiFontSize
    readonly property int fontSizeMd: titleFontSize
}
