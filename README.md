<div align="center">

# ad-shell

**A personal fork of [kj-shell](https://github.com/sebitaandrut/kj-shell): a minimalist Wayland desktop built with Umbriel and Quickshell, tuned for daily use on Ubuntu.**

<img src="docs/screenshots/hero.jpg" alt="ad-shell desktop with the app launcher open over a soft coral wallpaper" width="100%">

<sub>Frosted top bar, wallpaper-toned launcher and Inter as the interface font. Light mode.</sub>

</div>

---

> **AI Disclaimer:** This project was created and refined with the assistance of AI tools. Review the scripts and configuration files before running them on your system.

kj-shell is a **Ceramic Coral** desktop shell: a three-island top bar, launcher, file manager, control center and settings written in Qt6/QML, with stdlib-only Python helpers (`scripts/kj-*`), engineered for **0.00% idle CPU** on **Arch Linux** and **Ubuntu / Debian**.

**ad-shell** keeps all of that and adds a frosted-glass look that follows your wallpaper, a much more capable Files app, window grouping in the bar, phone integration and many fixes found in everyday use. Inside the system it is still called `kj-shell` (same commands, folders and session name), so everything in the original documentation still applies.

## What's new in this fork

### Frosted glass that follows your wallpaper

The bar, menus, launcher, Files and Settings are translucent with a blurred backdrop, like the Windows taskbar. The accent color and the tint of every surface are taken from the wallpaper's dominant hue, and text uses a soft gray-black instead of pure black. **Inter** is the default interface font and is installed by `install.sh`.

<p align="center">
  <img src="docs/screenshots/bar-light.png" alt="Top bar in light mode" width="100%"><br>
  <img src="docs/screenshots/bar-dark.png" alt="Top bar in dark mode" width="100%">
</p>

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/dark.jpg" alt="Files window in dark mode"></td>
    <td width="50%"><img src="docs/screenshots/settings.jpg" alt="Settings, Typography tab"></td>
  </tr>
  <tr>
    <td align="center"><sub>Dark mode keeps the bar readable over light wallpapers</sub></td>
    <td align="center"><sub>Settings: fonts and sizes, shared with GTK and Qt apps</sub></td>
  </tr>
</table>

### A Files app for every day

<img src="docs/screenshots/files.jpg" alt="Files window showing image thumbnails in grid view" width="100%">

- **Several windows at once:** `Super+E`, the bar button, the launcher or `Ctrl+N` open a new window when Files is already open. Copy and paste work across windows.
- **Newest first:** every folder opens sorted by date, most recent on top. Change the order in a folder (name, date, size, type) and it is remembered for that folder.
- **Right-click menu** opens right at the pointer, with "New folder" and "Open in new window".
- **Network places, bookmarks, archives and "show in folder"** from other apps, and Files is the default folder handler and file chooser.

### Windows grouped by app

<img align="right" src="docs/screenshots/window-groups.png" alt="Three Files windows grouped in one bar pill, with the list dropped down" width="300">

Several windows of the same app share one pill in the bar, with a count badge. Hover it and the list of windows drops down like a blind; click a row to focus that window, or click the pill to cycle through them. It works for every app.

<br clear="right">

### Screen capture per monitor

<img align="right" src="docs/screenshots/capture.png" alt="Capture popover with the monitor picker" width="300">

Choose which screen a capture takes (the laptop panel, an external monitor or all of them), and area or window selection lands on the right output on multi-monitor setups.

<br clear="right">

### Files from your phone

<img src="docs/screenshots/phone.png" alt="Notification: file received from the phone through KDE Connect" width="340">

Files sent with **KDE Connect** land in `~/Descargas/Celular` (or `~/Downloads/Phone`), and a notification opens them in Files with one click.

### And more

- Pick any picture as wallpaper from Settings or the Files right-click menu.
- Microphone controls in Sound settings, and a bar indicator while it is in use.
- Power profile selector on the battery card.
- Cursor color that follows the theme, kept in sync with GTK and Umbriel.
- Tray icons: left click opens the item's menu, middle click activates it.
- A polkit agent whose password dialog stays in front.
- Fixes: Wi-Fi connect, snap app icons, notifications that never expired, bar menus opening under the right button, smoother menu animations.

The full list is in the [commit history](https://github.com/Andrew7004/ad-shell/commits/main).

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

## Installation

`install.sh` automatically detects **Arch Linux** (`pacman`) or **Ubuntu / Debian** (`apt-get`) via `/etc/os-release`.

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

### Coexisting with GNOME, KDE Plasma, or Sway
- `install.sh` registers `/usr/share/wayland-sessions/kj-shell.desktop` (`kj-shell (Umbriel)`) so you can select it directly from **GDM, SDDM, LightDM, or `greetd`**.
- Portal overrides are strictly scoped to `~/.config/xdg-desktop-portal/umbriel-portals.conf`, leaving GNOME, Plasma, and Sway portals untouched.
- If an existing Display Manager is enabled, `install.sh` preserves it by default unless `--replace-dm` is passed.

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
