#!/usr/bin/env bash
# Safe, idempotent uninstaller for kj-shell (Arch Linux & Ubuntu/Debian)
# Removes only kj-shell assets and restores previous Display Manager / greetd backup when present.
# Never removes shared OS packages (PipeWire, NetworkManager, BlueZ, Qt6, portals).
set -euo pipefail

XDG_CFG="${XDG_CONFIG_HOME:-$HOME/.config}"

DRY_RUN=0
PURGE_CONFIG=0
KEEP_DM=0

usage() {
    cat << 'EOF'
Usage: ./uninstall.sh [options]

Options:
  --dry-run        Simulate all actions without modifying the system.
  --purge-config   Also remove user preferences (~/.config/kj-shell and ~/.config/umbriel/config.toml).
  --keep-dm        Do not disable greetd.service or modify Display Manager services.
  -h, --help       Show this help message.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)      DRY_RUN=1 ;;
        --purge-config) PURGE_CONFIG=1 ;;
        --keep-dm)      KEEP_DM=1 ;;
        -h|--help)      usage; exit 0 ;;
        *)              echo "Unknown option: $1" >&2; usage; exit 2 ;;
    esac
    shift
done

if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
    echo "Error: run ./uninstall.sh as your regular user (do not use sudo)." >&2
    exit 1
fi

if [[ -z "${HOME:-}" || "$HOME" == "/" || -z "$XDG_CFG" || "$XDG_CFG" == "/" ]]; then
    echo "Error: unsafe HOME or XDG_CONFIG_HOME value; aborting." >&2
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

remove_user_path() {
    local target="$1"
    if [[ -z "$target" || "$target" == "/" || "$target" == "$HOME" || "$target" == "$XDG_CFG" ]]; then
        echo "Error: refused to remove protected path: $target" >&2
        exit 1
    fi
    if [[ -e "$target" || -L "$target" ]]; then
        log "Removing user path: $target"
        run_cmd rm -rf -- "$target"
    fi
}

remove_system_path() {
    local target="$1"
    case "$target" in
        /usr/local/share/kj-shell|\
        /usr/share/wayland-sessions/kj-shell.desktop|\
        /etc/pam.d/kj-lock|\
        /etc/tmpfiles.d/kj-shell.conf|\
        /var/cache/kj-shell|\
        /etc/apt/preferences.d/kj-quickshell-ppa.pref)
            if [[ -e "$target" || -L "$target" ]]; then
                log "Removing system path: $target"
                run_cmd sudo rm -rf -- "$target"
            fi
            ;;
        *)
            echo "Error: refused to remove non-whitelisted system path: $target" >&2
            exit 1
            ;;
    esac
}

# 1. Stop running kj-shell Quickshell instance if active
if command -v qs >/dev/null 2>&1; then
    if qs list 2>/dev/null | grep -q "kj-shell"; then
        log "Stopping active kj-shell instance..."
        run_cmd qs kill -c kj-shell || true
    fi
fi

# 2. Remove user-space kj-shell assets (preserve personal settings unless --purge-config)
remove_user_path "$XDG_CFG/quickshell/kj-shell"
remove_user_path "$XDG_CFG/kj-shell/scripts"
remove_user_path "$XDG_CFG/xdg-desktop-portal/umbriel-portals.conf"
remove_user_path "$XDG_CFG/wireplumber/wireplumber.conf.d/51-kj-bluetooth-a2dp.conf"

if [[ "$PURGE_CONFIG" -eq 1 ]]; then
    remove_user_path "$XDG_CFG/kj-shell"
    remove_user_path "$XDG_CFG/umbriel/config.toml"
    remove_user_path "$XDG_CFG/umbriel/effects/kj-lift"
else
    log "Preserving user preferences in $XDG_CFG/kj-shell and $XDG_CFG/umbriel/config.toml (pass --purge-config to remove them)."
fi

# 3. Restore previous /etc/greetd/config.toml backup if one was created by install.sh
LATEST_GREETD_BAK=""
LATEST_GREETD_MTIME=0
for bak in /etc/greetd/config.toml.bak.*; do
    if [[ -f "$bak" ]]; then
        mt="$(stat -c '%Y' -- "$bak" 2>/dev/null || echo 0)"
        if [[ "$mt" -ge "$LATEST_GREETD_MTIME" ]]; then
            LATEST_GREETD_MTIME="$mt"
            LATEST_GREETD_BAK="$bak"
        fi
    fi
done
if [[ -n "$LATEST_GREETD_BAK" && -f "$LATEST_GREETD_BAK" ]]; then
    log "Found greetd backup: $LATEST_GREETD_BAK"
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] sudo install -Dm644 -- %s /etc/greetd/config.toml\n' "$LATEST_GREETD_BAK"
    else
        read -r -p "Restore $LATEST_GREETD_BAK to /etc/greetd/config.toml? [y/N]: " bak_ans
        if [[ "${bak_ans,,}" == "y" || "${bak_ans,,}" == "s" ]]; then
            sudo install -Dm644 -- "$LATEST_GREETD_BAK" /etc/greetd/config.toml
            log "Restored /etc/greetd/config.toml from backup."
        fi
    fi
fi

# 4. Safe Display Manager restoration BEFORE deleting greeter assets (prevents boot lockout)
if [[ "$KEEP_DM" -eq 0 ]] && systemctl is-enabled greetd.service >/dev/null 2>&1; then
    ALT_DMS=()
    for dm in gdm gdm3 sddm plasmalogin lightdm ly lxdm; do
        if systemctl list-unit-files "${dm}.service" --no-legend 2>/dev/null | grep -q "^${dm}\.service"; then
            ALT_DMS+=("${dm}.service")
        fi
    done

    if [[ "${#ALT_DMS[@]}" -gt 0 ]]; then
        RESTORE_DM="${ALT_DMS[0]}"
        log "Detected installed alternative Display Manager: $RESTORE_DM"
        if [[ "$DRY_RUN" -eq 1 ]]; then
            printf '[dry-run] prompt to disable greetd.service and enable %s\n' "$RESTORE_DM"
        else
            read -r -p "Disable greetd.service and re-enable $RESTORE_DM on boot? [Y/n]: " dm_ans
            if [[ -z "$dm_ans" || "${dm_ans,,}" == "y" || "${dm_ans,,}" == "s" ]]; then
                sudo systemctl disable greetd.service
                sudo systemctl enable "$RESTORE_DM"
                log "Restored $RESTORE_DM as the boot Display Manager."
            else
                log "Kept greetd.service enabled."
            fi
        fi
    else
        warn "greetd.service is enabled and no other Display Manager (gdm/gdm3/sddm/lightdm) was detected."
        if [[ "$DRY_RUN" -eq 1 ]]; then
            printf '[dry-run] prompt to disable greetd.service (system will boot to TTY)\n'
        else
            read -r -p "Disable greetd.service anyway? (system will boot to TTY) [y/N]: " tty_ans
            if [[ "${tty_ans,,}" == "y" || "${tty_ans,,}" == "s" ]]; then
                sudo systemctl disable greetd.service
                log "Disabled greetd.service."
            else
                log "Kept greetd.service enabled."
            fi
        fi
    fi
fi

# 5. Remove kj-shell system files (strictly whitelisted paths only)
GREETD_NEEDS_ASSETS=0
if systemctl is-enabled greetd.service >/dev/null 2>&1 \
    && [[ -f /etc/greetd/config.toml ]] \
    && grep -q "/usr/local/share/kj-shell" /etc/greetd/config.toml 2>/dev/null; then
    GREETD_NEEDS_ASSETS=1
fi
if [[ "$GREETD_NEEDS_ASSETS" -eq 1 ]]; then
    warn "Keeping /usr/local/share/kj-shell because greetd.service is still enabled and /etc/greetd/config.toml references it."
else
    remove_system_path /usr/local/share/kj-shell
fi
remove_system_path /usr/share/wayland-sessions/kj-shell.desktop
remove_system_path /etc/pam.d/kj-lock
remove_system_path /etc/tmpfiles.d/kj-shell.conf
remove_system_path /var/cache/kj-shell
remove_system_path /etc/apt/preferences.d/kj-quickshell-ppa.pref

log "kj-shell files removed cleanly."
log "Shared system packages (PipeWire, NetworkManager, BlueZ, Qt6, portals) were intentionally kept."
if command -v pacman >/dev/null 2>&1; then
    log "Optional: to remove core compositor/shell packages manually, run: sudo pacman -Rs umbriel quickshell"
elif command -v apt-get >/dev/null 2>&1; then
    log "Optional: to remove core compositor/shell packages manually, run: sudo apt remove umbriel quickshell"
elif command -v dnf >/dev/null 2>&1; then
    log "Optional: to remove core compositor/shell packages manually, run: sudo dnf remove umbriel quickshell (and 'sudo dnf copr disable scottames/noctalia')"
fi
