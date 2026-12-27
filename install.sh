#!/usr/bin/env bash
# Idempotent Arch Linux installer for kj-shell (Umbriel + Quickshell + greetd)
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
XDG_CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
STAMP="$(date +%Y%m%d-%H%M%S)"

DRY_RUN=0
WITH_KITTY=0
WITH_ARCHIVES=0
WITH_RECORDER=0
SKIP_GREETD=0

usage() {
    cat << 'EOF'
Uso: ./install.sh [opciones]

Opciones:
  --dry-run        Simula todas las acciones sin modificar el sistema.
  --with-kitty     Instala y configura kitty (desactivado por defecto).
  --with-archives  Instala extractores opcionales oficiales (7zip, unrar).
  --with-recorder  Instala grabador de pantalla (wf-recorder oficial; gpu-screen-recorder desde AUR si hay yay/paru).
  --skip-greetd    Omite la configuración de /etc/greetd y systemctl enable greetd.
  -h, --help       Muestra esta ayuda.
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run)       DRY_RUN=1 ;;
        --with-kitty)    WITH_KITTY=1 ;;
        --with-archives) WITH_ARCHIVES=1 ;;
        --with-recorder) WITH_RECORDER=1 ;;
        --skip-greetd)   SKIP_GREETD=1 ;;
        -h|--help)       usage; exit 0 ;;
        *)               echo "Opción desconocida: $1" >&2; usage; exit 2 ;;
    esac
    shift
done

if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
    echo "Error: ejecutá ./install.sh como tu usuario normal (no con sudo)." >&2
    exit 1
fi

log()  { printf '[kj-shell] %s\n' "$*"; }
warn() { printf '[kj-shell][AVISO] %s\n' "$*" >&2; }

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
        log "Enlace ya actualizado: $dst -> $src"
        return 0
    fi
    run_cmd mkdir -p -- "$(dirname -- "$dst")"
    if [[ -e "$dst" || -L "$dst" ]]; then
        local bak="${dst}.bak.${STAMP}"
        log "Respaldando existente: $dst -> $bak"
        run_cmd mv -- "$dst" "$bak"
    fi
    log "Enlazando: $dst -> $src"
    run_cmd ln -s -- "$src" "$dst"
}

# 1. Dependencias oficiales de Arch Linux
OFFICIAL_PKGS=(
    umbriel quickshell python
    qt6-base qt6-declarative qt6-wayland qt6-svg
    ttf-ibm-plex
    networkmanager bluez bluez-utils
    pipewire wireplumber pipewire-pulse pipewire-alsa
    xdg-desktop-portal xdg-desktop-portal-gtk xdg-desktop-portal-wlr
    xdg-user-dirs xdg-utils
    grim slurp wl-clipboard glib2 libarchive util-linux
)
[[ "$SKIP_GREETD" -eq 0 ]]    && OFFICIAL_PKGS+=(greetd)
[[ "$WITH_KITTY" -eq 1 ]]     && OFFICIAL_PKGS+=(kitty)
[[ "$WITH_ARCHIVES" -eq 1 ]]  && OFFICIAL_PKGS+=(7zip unrar)
[[ "$WITH_RECORDER" -eq 1 ]]  && OFFICIAL_PKGS+=(wf-recorder)

log "Instalando/verificando paquetes oficiales (${#OFFICIAL_PKGS[@]})..."
run_cmd sudo pacman -S --needed --noconfirm "${OFFICIAL_PKGS[@]}"

# Opcional AUR para grabación acelerada por GPU (--with-recorder)
if [[ "$WITH_RECORDER" -eq 1 ]]; then
    AUR_HELPER=""
    if command -v paru >/dev/null 2>&1; then
        AUR_HELPER="paru"
    elif command -v yay >/dev/null 2>&1; then
        AUR_HELPER="yay"
    fi
    if [[ -n "$AUR_HELPER" ]]; then
        log "AUR detectado ($AUR_HELPER): instalando gpu-screen-recorder (opcional)..."
        run_cmd "$AUR_HELPER" -S --needed --noconfirm gpu-screen-recorder || warn "No se pudo instalar gpu-screen-recorder desde AUR; se usará wf-recorder."
    else
        warn "Sin helper AUR (yay/paru): se usará wf-recorder (oficial). Para máxima captura GPU podés instalar luego 'gpu-screen-recorder' desde AUR."
    fi
fi

# 2. Carpetas XDG y enlaces de configuración de usuario
log "Configurando directorios XDG y enlaces en $XDG_CFG..."
run_cmd mkdir -p -- "$XDG_CFG/quickshell" "$XDG_CFG/kj-shell" "$XDG_CFG/umbriel" "$XDG_CFG/xdg-desktop-portal"
if command -v xdg-user-dirs-update >/dev/null 2>&1; then
    run_cmd xdg-user-dirs-update
fi

backup_and_link "$REPO_DIR/shell"                 "$XDG_CFG/quickshell/kj-shell"
backup_and_link "$REPO_DIR/scripts"               "$XDG_CFG/kj-shell/scripts"
backup_and_link "$REPO_DIR/compositor/config.toml" "$XDG_CFG/umbriel/config.toml"

# Asegurar permisos ejecutables en scripts
run_cmd chmod +x "$REPO_DIR/scripts/"*

# Portal XDG para tema Claro/Oscuro y capturas en Wayland
PORTALS_CONF="$XDG_CFG/xdg-desktop-portal/portals.conf"
if [[ ! -f "$PORTALS_CONF" ]]; then
    log "Creando $PORTALS_CONF..."
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] escribir %s\n' "$PORTALS_CONF"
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

# Kitty (solo si --with-kitty)
if [[ "$WITH_KITTY" -eq 1 ]]; then
    log "Configurando kitty (--with-kitty)..."
    run_cmd mkdir -p -- "$XDG_CFG/kitty"
    backup_and_link "$REPO_DIR/kitty/kitty.conf" "$XDG_CFG/kitty/kitty.conf"
    backup_and_link "$REPO_DIR/kitty/themes"     "$XDG_CFG/kitty/themes"
    if [[ ! -e "$XDG_CFG/kitty/kj-theme.conf" ]]; then
        run_cmd cp -- "$REPO_DIR/kitty/themes/kj-light.conf" "$XDG_CFG/kitty/kj-theme.conf"
    fi
fi

# Validar configuración de Umbriel
if command -v umbriel >/dev/null 2>&1; then
    log "Validando configuración de Umbriel..."
    run_cmd umbriel config validate -c "$REPO_DIR/compositor/config.toml"
    run_cmd umbriel config validate -c "$REPO_DIR/compositor/greeter.toml"
fi

# 3. Habilitación de servicios de red, Bluetooth y PipeWire/WirePlumber
log "Habilitando servicios de red (NetworkManager) y Bluetooth..."
run_cmd sudo systemctl enable --now NetworkManager.service
run_cmd sudo systemctl enable --now bluetooth.service

log "Habilitando servicios de usuario de PipeWire / WirePlumber..."
if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run] systemctl --user enable --now pipewire.service pipewire-pulse.service wireplumber.service\n'
else
    systemctl --user enable --now pipewire.service pipewire-pulse.service wireplumber.service 2>/dev/null \
        || systemctl --user enable pipewire.service pipewire-pulse.service wireplumber.service 2>/dev/null \
        || warn "No se pudo habilitar PipeWire en esta sesión; ejecutá 'systemctl --user enable --now pipewire pipewire-pulse wireplumber' al iniciar sesión."
fi

# 4. Configuración segura de greetd
if [[ "$SKIP_GREETD" -eq 0 ]]; then
    log "Preparando greetd y activos del greeter en /usr/local/share/kj-shell..."
    if [[ "$DRY_RUN" -eq 0 ]] && (! command -v umbriel >/dev/null 2>&1 || ! command -v qs >/dev/null 2>&1); then
        echo "Error: 'umbriel' o 'qs' no están en PATH; no se configurará greetd." >&2
        exit 1
    fi

    # Detectar otros display managers habilitados
    for dm in gdm sddm lightdm ly lxdm; do
        if systemctl is-enabled "${dm}.service" >/dev/null 2>&1; then
            warn "Otro display manager está habilitado: ${dm}.service (deshabilitalo antes de activar greetd)."
        fi
    done

    run_cmd sudo mkdir -p /usr/local/share/kj-shell /etc/greetd
    run_cmd sudo cp -a "$REPO_DIR/shell" "$REPO_DIR/compositor" /usr/local/share/kj-shell/
    run_cmd sudo chmod -R a+rX /usr/local/share/kj-shell

    run_cmd sudo install -Dm644 "$REPO_DIR/greetd/tmpfiles-kj-shell.conf" /etc/tmpfiles.d/kj-shell.conf
    if command -v systemd-tmpfiles >/dev/null 2>&1; then
        run_cmd sudo systemd-tmpfiles --create /etc/tmpfiles.d/kj-shell.conf
    fi

    GREETD_TMP="$(mktemp)"
    trap 'rm -f -- "$GREETD_TMP"' EXIT
    sed "s/__USER__/${USER}/g" "$REPO_DIR/greetd/config.toml" > "$GREETD_TMP"
    if [[ -f /etc/greetd/config.toml ]]; then
        log "Respaldando /etc/greetd/config.toml -> /etc/greetd/config.toml.bak.${STAMP}"
        run_cmd sudo cp -- /etc/greetd/config.toml "/etc/greetd/config.toml.bak.${STAMP}"
    fi
    run_cmd sudo install -Dm644 "$GREETD_TMP" /etc/greetd/config.toml

    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] solicitar confirmación explícita y ejecutar: sudo systemctl enable greetd.service\n'
    else
        read -r -p "¿Habilitar greetd.service al arranque ahora? [s/N]: " ans
        if [[ "${ans,,}" == "s" || "${ans,,}" == "y" ]]; then
            sudo systemctl enable greetd.service
            log "greetd.service habilitado. Reiniciá para ingresar al escritorio."
        else
            log "greetd.service no fue habilitado. Podés activarlo luego con: sudo systemctl enable greetd.service"
        fi
    fi
else
    log "Omitiendo greetd (--skip-greetd)."
fi

log "Instalación finalizada. Para iniciar manualmente desde TTY: umbriel"
