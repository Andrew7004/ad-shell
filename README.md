# kj-shell

> **AI Disclaimer:** This project was created and refined with the assistance of AI tools. Review the scripts and configuration files before running them on your system.

Minimalist **Ceramic Coral** Wayland desktop shell built with **Umbriel** and **Quickshell** (Qt6/QML), backed by stdlib-only Python helpers (`scripts/kj-*`). Engineered for **0.00% idle CPU**, lazy memory mounting, and strict session security across **Arch Linux** and **Ubuntu / Debian**.

## Highlights
- **TopBar & Window Management:** 3-island bar with quick window hover-close, Tray menus, and smooth Ceramic Coral transitions.
- **System Monitor & Media:** Live CPU/Temp/RAM/Net capsule with sparkline popover, plus MPRIS Now Playing pill and LockScreen controls.
- **File Manager & Built-in Gallery:** Live folder sync, recursive search (`Ctrl+F`), USB & read-only `.iso` mounting, archive extraction, and native image/video viewer.
- **Power & Personalization:** Idle display off, auto-lock, and suspend; scheduled Light/Dark theme; animation speed slider, typography controls, and per-app audio mixer.
- **Lightweight & Hardened:** 0.00% idle CPU, lazy-mounted windows/popovers, fail-closed PAM lock screen, and strict session/filesystem hardening.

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
