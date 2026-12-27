#!/usr/bin/env bash
# Idempotent Arch Linux installer for kj-shell (Umbriel + Quickshell + greetd)
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
XDG_CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
STAMP="$(date +%Y%m%d-%H%M%S)"

DRY_RUN=0
DEV_MODE=0
WITH_KITTY=0
WITH_ARCHIVES=0
WITH_RECORDER=0
SKIP_GREETD=0

usage() {
    cat << 'EOF'
Usage: ./install.sh [options]

Options:
  --dry-run        Simulate all actions without modifying the system.
  --dev            Symlink shell/ and scripts/ to the repository (development mode); config.toml is always copied.
  --with-kitty     Install and configure kitty (disabled by default).
  --with-archives  Install optional official archive extractors (7zip, unrar).
  --with-recorder  Install screen recorder (official wf-recorder; gpu-screen-recorder from AUR if yay/paru is present).
  --skip-greetd    Skip /etc/greetd configuration and systemctl enable greetd.
  -h, --help       Show this help message.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)       DRY_RUN=1 ;;
        --dev)           DEV_MODE=1 ;;
        --with-kitty)    WITH_KITTY=1 ;;
        --with-archives) WITH_ARCHIVES=1 ;;
        --with-recorder) WITH_RECORDER=1 ;;
        --skip-greetd)   SKIP_GREETD=1 ;;
        -h|--help)       usage; exit 0 ;;
        *)               echo "Unknown option: $1" >&2; usage; exit 2 ;;
    esac
    shift
done

if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
    echo "Error: run ./install.sh as your regular user (do not use sudo)." >&2
    exit 1
fi

log()  { printf '[kj-shell] %s\n' "$*"; }
warn() { printf '[kj-shell][WARN] %s\n' "$*" >&2; }

run_cmd() {
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] %s\n' "$*"
    else
        "$@"
    fi
}

backup_and_link() {
    local src="$1"
    local dst="$2"
    if [[ -L "$dst" ]] && [[ "$(readlink -f -- "$dst")" == "$(readlink -f -- "$src")" ]]; then
        log "Symlink already up to date: $dst -> $src"
        return 0
    fi
    run_cmd mkdir -p -- "$(dirname -- "$dst")"
    if [[ -e "$dst" || -L "$dst" ]]; then
        local bak="${dst}.bak.${STAMP}"
        log "Backing up existing path: $dst -> $bak"
        run_cmd mv -- "$dst" "$bak"
    fi
    log "Linking: $dst -> $src"
    run_cmd ln -s -- "$src" "$dst"
}

install_asset() {
    local src="$1"
    local dst="$2"
    if [[ "$DEV_MODE" -eq 1 ]]; then
        backup_and_link "$src" "$dst"
        return 0
    fi
    run_cmd mkdir -p -- "$(dirname -- "$dst")"
    if [[ -L "$dst" ]]; then
        log "Replacing symlink with standalone copy: $dst"
        run_cmd rm -f -- "$dst"
    elif [[ -e "$dst" ]]; then
        log "Updating copy: $dst"
        run_cmd rm -rf -- "$dst"
    else
        log "Copying: $src -> $dst"
    fi
    run_cmd cp -a -- "$src" "$dst"
}

install_user_config() {
    local src="$1"
    local dst="$2"
    run_cmd mkdir -p -- "$(dirname -- "$dst")"
    if [[ -L "$dst" ]]; then
        log "Converting symlink into standalone user config: $dst"
        local tmp_cfg="${dst}.copy.${STAMP}"
        run_cmd cp -L -- "$dst" "$tmp_cfg"
        run_cmd rm -f -- "$dst"
        run_cmd mv -- "$tmp_cfg" "$dst"
        run_cmd chmod 644 -- "$dst"
        return 0
    fi
    if [[ -f "$dst" ]]; then
        log "Preserving existing user config: $dst"
        return 0
    fi
    log "Copying initial user config: $src -> $dst"
    run_cmd cp -- "$src" "$dst"
    run_cmd chmod 644 -- "$dst"
}

# 1. Official Arch Linux dependencies
OFFICIAL_PKGS=(
    umbriel quickshell python
    qt6-base qt6-declarative qt6-wayland qt6-svg qt6-imageformats
    qt6-multimedia qt6-multimedia-ffmpeg ffmpeg
    ttf-ibm-plex
    networkmanager bluez bluez-utils
    pipewire wireplumber pipewire-pulse pipewire-alsa
    xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-wlr
    xdg-user-dirs xdg-utils libnotify udisks2
    grim slurp wl-clipboard glib2 libarchive util-linux
)
[[ "$SKIP_GREETD" -eq 0 ]]    && OFFICIAL_PKGS+=(greetd)
[[ "$WITH_KITTY" -eq 1 ]]     && OFFICIAL_PKGS+=(kitty)
[[ "$WITH_ARCHIVES" -eq 1 ]]  && OFFICIAL_PKGS+=(7zip unrar)
[[ "$WITH_RECORDER" -eq 1 ]]  && OFFICIAL_PKGS+=(wf-recorder)

log "Installing/verifying official packages (${#OFFICIAL_PKGS[@]})..."
run_cmd sudo pacman -S --needed --noconfirm "${OFFICIAL_PKGS[@]}"

# Optional AUR package for GPU-accelerated screen recording (--with-recorder)
if [[ "$WITH_RECORDER" -eq 1 ]]; then
    AUR_HELPER=""
    if command -v paru >/dev/null 2>&1; then
        AUR_HELPER="paru"
    elif command -v yay >/dev/null 2>&1; then
        AUR_HELPER="yay"
    fi
    if [[ -n "$AUR_HELPER" ]]; then
        log "AUR helper detected ($AUR_HELPER): installing gpu-screen-recorder (optional)..."
        run_cmd "$AUR_HELPER" -S --needed --noconfirm gpu-screen-recorder || warn "Could not install gpu-screen-recorder from AUR; falling back to wf-recorder."
    else
        warn "No AUR helper (yay/paru) found: using official wf-recorder. Install 'gpu-screen-recorder' from AUR later for GPU-accelerated recording."
    fi
fi

# 2. XDG directories and user configuration
log "Configuring XDG directories in $XDG_CFG..."
run_cmd mkdir -p -- "$XDG_CFG/quickshell" "$XDG_CFG/kj-shell" "$XDG_CFG/umbriel" "$XDG_CFG/xdg-desktop-portal"
if command -v xdg-user-dirs-update >/dev/null 2>&1; then
    run_cmd xdg-user-dirs-update
fi

install_asset       "$REPO_DIR/shell"                 "$XDG_CFG/quickshell/kj-shell"
install_asset       "$REPO_DIR/scripts"               "$XDG_CFG/kj-shell/scripts"
install_user_config "$REPO_DIR/compositor/config.toml" "$XDG_CFG/umbriel/config.toml"

# Ensure executable permissions on helper scripts
run_cmd chmod +x "$REPO_DIR/scripts/kj-"*
if [[ "$DEV_MODE" -eq 0 ]]; then
    run_cmd chmod +x "$XDG_CFG/kj-shell/scripts/kj-"*
fi

# XDG Desktop Portal config for Light/Dark scheme and Wayland screen capture
PORTALS_CONF="$XDG_CFG/xdg-desktop-portal/portals.conf"
if [[ ! -f "$PORTALS_CONF" ]]; then
    log "Creating $PORTALS_CONF..."
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] write %s\n' "$PORTALS_CONF"
    else
        cat > "$PORTALS_CONF" << 'EOF'
[preferred]
default=gtk
org.freedesktop.impl.portal.Settings=gtk
org.freedesktop.impl.portal.ScreenCast=wlr
org.freedesktop.impl.portal.Screenshot=wlr
EOF
    fi
fi

# WirePlumber: avoid broken a2dp-duplex profile on TWS Bluetooth speakers (force clean a2dp-sink)
WP_BT_CONF="$XDG_CFG/wireplumber/wireplumber.conf.d/51-kj-bluetooth-a2dp.conf"
if [[ ! -f "$WP_BT_CONF" ]]; then
    log "Creating $WP_BT_CONF..."
    run_cmd mkdir -p -- "$(dirname -- "$WP_BT_CONF")"
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] write %s\n' "$WP_BT_CONF"
    else
        cat > "$WP_BT_CONF" << 'EOF'
monitor.bluez.properties = {
  bluez5.roles = [ a2dp_source hfp_ag hsp_ag ]
}
EOF
    fi
fi

# Kitty terminal config (only when --with-kitty is passed)
if [[ "$WITH_KITTY" -eq 1 ]]; then
    log "Configuring kitty (--with-kitty)..."
    run_cmd mkdir -p -- "$XDG_CFG/kitty"
    install_asset "$REPO_DIR/kitty/kitty.conf" "$XDG_CFG/kitty/kitty.conf"
    install_asset "$REPO_DIR/kitty/themes"     "$XDG_CFG/kitty/themes"
    if [[ ! -e "$XDG_CFG/kitty/kj-theme.conf" ]]; then
        run_cmd cp -- "$REPO_DIR/kitty/themes/kj-light.conf" "$XDG_CFG/kitty/kj-theme.conf"
    fi
fi

# Validate Umbriel configuration
if command -v umbriel >/dev/null 2>&1; then
    log "Validating Umbriel configuration..."
    run_cmd umbriel config validate -c "$REPO_DIR/compositor/config.toml"
    run_cmd umbriel config validate -c "$REPO_DIR/compositor/greeter.toml"
fi

# 3. Enable NetworkManager, Bluetooth, and PipeWire/WirePlumber services
log "Enabling NetworkManager and Bluetooth services..."
run_cmd sudo systemctl enable --now NetworkManager.service
run_cmd sudo systemctl enable --now bluetooth.service

log "Enabling PipeWire / WirePlumber user services..."
if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run] systemctl --user enable --now pipewire.service pipewire-pulse.service wireplumber.service\n'
else
    systemctl --user enable --now pipewire.service pipewire-pulse.service wireplumber.service 2>/dev/null \
        || systemctl --user enable pipewire.service pipewire-pulse.service wireplumber.service 2>/dev/null \
        || warn "Could not enable PipeWire in this session; run 'systemctl --user enable --now pipewire pipewire-pulse wireplumber' after logging in."
fi

# 4. Safe greetd setup
if [[ "$SKIP_GREETD" -eq 0 ]]; then
    log "Preparing greetd and greeter assets in /usr/local/share/kj-shell..."
    if [[ "$DRY_RUN" -eq 0 ]] && (! command -v umbriel >/dev/null 2>&1 || ! command -v qs >/dev/null 2>&1); then
        echo "Error: 'umbriel' or 'qs' not found in PATH; skipping greetd configuration." >&2
        exit 1
    fi

    # Detect other enabled display managers
    for dm in gdm sddm lightdm ly lxdm; do
        if systemctl is-enabled "${dm}.service" >/dev/null 2>&1; then
            warn "Another display manager is enabled: ${dm}.service (disable it before enabling greetd)."
        fi
    done

    run_cmd sudo mkdir -p /usr/local/share/kj-shell /etc/greetd
    run_cmd sudo rm -rf /usr/local/share/kj-shell/shell /usr/local/share/kj-shell/compositor
    run_cmd sudo cp -a "$REPO_DIR/shell" "$REPO_DIR/compositor" /usr/local/share/kj-shell/
    run_cmd sudo chmod -R a+rX /usr/local/share/kj-shell

    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] install /etc/tmpfiles.d/kj-shell.conf (for user %s)\n' "$USER"
        printf '[dry-run] install /etc/greetd/config.toml\n'
    else
        TMPFILES_TMP="$(mktemp)"
        GREETD_TMP="$(mktemp)"
        trap 'rm -f -- "$TMPFILES_TMP" "$GREETD_TMP"' EXIT
        TARGET_USER="$(id -un)"
        sed "s/__USER__/${TARGET_USER}/g" "$REPO_DIR/greetd/tmpfiles-kj-shell.conf" > "$TMPFILES_TMP"
        sudo install -Dm644 "$TMPFILES_TMP" /etc/tmpfiles.d/kj-shell.conf
        if command -v systemd-tmpfiles >/dev/null 2>&1; then
            sudo systemd-tmpfiles --create /etc/tmpfiles.d/kj-shell.conf
        fi

        # Seed shared greeter theme file with current shell theme if present
        if [[ -f "$XDG_CFG/kj-shell/theme" && -w /var/cache/kj-shell/theme ]]; then
            cp -- "$XDG_CFG/kj-shell/theme" /var/cache/kj-shell/theme
        fi

        cp -- "$REPO_DIR/greetd/config.toml" "$GREETD_TMP"
        if [[ -f /etc/greetd/config.toml ]] && ! cmp -s /etc/greetd/config.toml "$GREETD_TMP"; then
            log "Backing up /etc/greetd/config.toml -> /etc/greetd/config.toml.bak.${STAMP}"
            sudo cp -- /etc/greetd/config.toml "/etc/greetd/config.toml.bak.${STAMP}"
        fi
        sudo install -Dm644 "$GREETD_TMP" /etc/greetd/config.toml
    fi

    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] prompt for confirmation and run: sudo systemctl enable greetd.service\n'
    else
        read -r -p "Enable greetd.service on boot now? [y/N]: " ans
        if [[ "${ans,,}" == "y" || "${ans,,}" == "s" ]]; then
            sudo systemctl enable greetd.service
            log "greetd.service enabled. Reboot to enter the desktop."
        else
            log "greetd.service was not enabled. You can enable it later with: sudo systemctl enable greetd.service"
        fi
    fi
else
    log "Skipping greetd (--skip-greetd)."
fi

log "Installation complete. To start manually from a TTY: umbriel"
