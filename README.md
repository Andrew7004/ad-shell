<div align="center">

# ad-shell

A personal fork of [kj-shell](https://github.com/sebitaandrut/kj-shell): a minimalist Wayland desktop<br>built with Umbriel and Quickshell, tuned for daily use on Ubuntu.<br>**Its colors follow your wallpaper.**

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/hero-dark.webp">
  <img src="docs/screenshots/hero-light.webp" alt="ad-shell desktop: frosted top bar, Files window and the app launcher" width="100%">
</picture>

<sub>Screenshots follow your GitHub theme: light or dark, each on the shell's own default wallpaper.</sub>

</div>

> **AI Disclaimer:** This project was created and refined with the assistance of AI tools. Review the scripts and configuration files before running them on your system.

kj-shell is a **Ceramic Coral** desktop shell: a three-island top bar, launcher, file manager, control center and settings written in Qt6/QML, with stdlib-only Python helpers (`scripts/kj-*`), engineered for **0.00% idle CPU** on **Arch Linux**, **Ubuntu / Debian** and, in this fork, **Fedora**.

**ad-shell** keeps all of that and adds a frosted-glass look that follows your wallpaper, a much more capable Files app, window grouping in the bar, phone integration and many fixes found in everyday use. Inside the system it is still called `kj-shell` (same commands, folders and session name), so everything in the original documentation still applies.

## What's new in this fork

### 🎨 Colors that follow your wallpaper

**Change the wallpaper and the whole desktop changes color with it.** ad-shell reads the wallpaper's dominant hue and builds the color scheme from it: the accent color, the tint of the top bar, menus, launcher, Files and Settings, in light and dark mode. No theme to pick, nothing to configure.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/tone-dark.webp">
  <img src="docs/screenshots/tone-light.webp" alt="The same shell over a blue, a green and a violet wallpaper, each tinted to match" width="100%">
</picture>

<p align="center"><sub>The same desktop over three wallpapers. Both options are on by default and can be turned off in Settings › Appearance. The bundled wallpapers keep the coral accent.</sub></p>

### Frosted glass

The bar, menus, launcher, Files and Settings are translucent over a blurred backdrop, text uses a soft gray-black instead of pure black, and **Inter** is the default interface font.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/bar-dark.webp">
  <img src="docs/screenshots/bar-light.webp" alt="The top bar: window pill and status island" width="100%">
</picture>

### A Files app for every day

- **Several windows at once:** `Super+E`, the bar button, the launcher or `Ctrl+N` open a new window when Files is already open, with copy and paste across windows.
- **Newest first:** folders open sorted by date. Change the order in a folder and it is remembered for that folder.
- **Right-click menu at the pointer**, with "New folder" and "Open in new window".
- **Network places, bookmarks and archives**, and Files is the default folder handler and file chooser.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/files-dark.webp">
  <img src="docs/screenshots/files-light.webp" alt="Files window in grid view with image thumbnails" width="100%">
</picture>

### Small touches

- **Windows grouped by app:** several windows of one app share a pill with a count badge; hover it and the list drops down like a blind.
- **Capture per monitor:** choose the laptop panel, an external monitor or all of them.
- **Files from your phone:** files sent with **KDE Connect** land in `~/Descargas/Celular` (or `~/Downloads/Phone`) and a notification opens them in Files.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/touches-dark.webp">
  <img src="docs/screenshots/touches-light.webp" alt="Grouped windows list, capture monitor picker and a KDE Connect notification" width="100%">
</picture>

### Settings and launcher

Fonts and sizes shared with GTK and Qt apps, a wallpaper picker, microphone controls, a power profile selector, a cursor color that follows the theme, and a launcher tinted with the wallpaper's tone.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/apps-dark.webp">
  <img src="docs/screenshots/apps-light.webp" alt="Settings on the Typography tab and the app launcher" width="100%">
</picture>

<details>
<summary><b>And more</b></summary>

- Tray icons: left click opens the item's menu, middle click activates it.
- A polkit agent whose password dialog stays in front.
- A bar indicator while the microphone is in use.
- Fixes: Wi-Fi connect, snap app icons, notifications that never expired, bar menus opening under the right button, smoother menu animations.

The full list is in the [commit history](https://github.com/Andrew7004/ad-shell/commits/main).

</details>

## Get it

```bash
git clone https://github.com/Andrew7004/ad-shell.git
cd ad-shell
./install.sh --dry-run   # see what will be installed, nothing is changed
./install.sh
```

Then choose **kj-shell (Umbriel)** on the login screen. The options below are the same as in the original project.

## Requirements
- **Arch Linux:** `pacman` and `sudo` (official repositories; optional `paru`/`yay` for AUR `gpu-screen-recorder`).
- **Ubuntu / Debian:** Ubuntu 25.04+ / 26.04 LTS or Debian Trixie/Sid (Qt 6.8+ and Python 3.11+ recommended) with `apt-get` and `sudo`.
- **Fedora:** Fedora 44+ (Workstation, KDE Plasma or any spin) with `dnf` and `sudo`.

## Installation

`install.sh` automatically detects **Arch Linux** (`pacman`), **Ubuntu / Debian** (`apt-get`) or **Fedora** (`dnf`) via `/etc/os-release`.

```bash
./install.sh --dry-run                       # Preview every action without modifying the system
./install.sh                                 # Core desktop (Umbriel, Quickshell, Network, BT, PipeWire, greetd)
./install.sh --with-kitty                    # Include optional kitty terminal configuration
./install.sh --with-archives --with-recorder # Optional: 7zip/unrar and screen recorder
./install.sh --skip-greetd                   # Keep your existing Display Manager (GDM, SDDM, LightDM)
./install.sh --replace-dm                    # Disable existing Display Manager and switch to greetd (prompts)
./install.sh --dev                           # Symlink shell/ and scripts/ to this repo for development
```

### Ubuntu / Debian Notes
- **Umbriel:** Installed from the official Noctalia signed APT repository (`https://pkg.noctalia.dev/deb`). `install.sh` extracts only the GPG keyring via `dpkg-deb --fsys-tarfile` (never runs `dpkg -i` as `root`).
- **Quickshell:** Installed from official Ubuntu/Debian APT repositories when available. On older Ubuntu releases where it is absent, `install.sh` asks confirmation before adding `ppa:avengemedia/danklinux` and applies strict APT pinning (`/etc/apt/preferences.d/kj-quickshell-ppa.pref`) scoped **exclusively** to `quickshell`.
- **Optional `.rar` extraction:** On Ubuntu, `unrar` requires the `multiverse` repository; `install.sh` treats it as best-effort and will not abort if unavailable.

### Fedora Notes
- **Quickshell** comes from Fedora's official repositories (packaged since Fedora 44).
- **Umbriel** is not in Fedora's official repositories yet. `install.sh` asks before enabling the community Copr [`scottames/noctalia`](https://copr.fedorainfracloud.org/coprs/scottames/noctalia/), which packages Umbriel for Fedora 44+ (x86_64 and aarch64).
- **FFmpeg:** Fedora's `ffmpeg-free` is used. Video thumbnails and playback of patent-encumbered codecs (H.264/HEVC) need RPM Fusion's `ffmpeg`.
- **Archives:** `--with-archives` installs `7zip`; `unrar` is only available from RPM Fusion nonfree.
- **Fedora KDE:** SDDM or Plasma Login stays your login screen; pick **kj-shell (Umbriel)** there. `--replace-dm` switches to greetd (Fedora's `greetd` package ships its SELinux policy). If the greetd login screen ever fails, `Ctrl+Alt+F2` and `sudo systemctl disable greetd.service && sudo systemctl enable sddm.service` bring SDDM back.
- Fedora support is new and was checked with a dry run of the installer, not yet on a real Fedora machine: reports are welcome.

### Coexisting with GNOME, KDE Plasma, or Sway
- `install.sh` registers `/usr/share/wayland-sessions/kj-shell.desktop` (`kj-shell (Umbriel)`) so you can select it directly from **GDM, SDDM, LightDM, or `greetd`**.
- Portal overrides are strictly scoped to `~/.config/xdg-desktop-portal/umbriel-portals.conf`, leaving GNOME, Plasma, and Sway portals untouched.
- If an existing Display Manager is enabled, `install.sh` preserves it by default unless `--replace-dm` is passed.

## Updating

**Settings > System > Updates** tells you when the repository you installed from has a new version, with the list of changes. **Update** opens a terminal that pulls the new version and runs `install.sh` again with the options you used, so it can ask for your password there. Your preferences (`~/.config/kj-shell`) and `~/.config/umbriel/config.toml` are kept.

To update by hand, from the folder you cloned:

```bash
git pull
./install.sh            # same options as the first time; with --dev, git pull is enough
```

## Uninstallation

`uninstall.sh` safely removes only `kj-shell` assets, preserves shared OS packages (PipeWire, NetworkManager, BlueZ, Qt6, portals), offers to restore `/etc/greetd/config.toml.bak.*`, and re-enables your previous Display Manager if present.

```bash
./uninstall.sh --dry-run        # Preview removal without modifying the system
./uninstall.sh                  # Remove kj-shell assets (keeps ~/.config/kj-shell & umbriel config.toml)
./uninstall.sh --purge-config   # Also remove user preferences and ~/.config/umbriel/config.toml
./uninstall.sh --keep-dm        # Do not modify greetd.service or Display Manager units
```

## Services & Recovery
- Enables `NetworkManager.service`, `bluetooth.service`, user `pipewire`/`wireplumber`, installs `/etc/pam.d/kj-lock`, and optionally enables `greetd.service` (prompts before enabling).
- **TTY recovery** (`Ctrl+Alt+F2`): `sudo systemctl disable --now greetd.service`
