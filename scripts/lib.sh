#!/usr/bin/env bash
# ==============================================================================
# Shared Library for Serpantinum (Modified by Eng: Zeyad Shehata)
# ==============================================================================

SERP_EDITION_VERSION="3.0.0"
SERP_REPO_URL="${SERP_REPO_URL:-https://github.com/zeyad-shehata/serpantinum.git}"
SERP_STATE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/serpantinum-zeyad"
SERP_BACKUP_ROOT="$SERP_STATE_DIR/backups"

C_CYAN=$'\033[1;36m'
C_BLUE=$'\033[1;34m'
C_MAGENTA=$'\033[1;35m'
C_GREEN=$'\033[1;32m'
C_YELLOW=$'\033[1;33m'
C_RED=$'\033[1;31m'
C_DIM=$'\033[2m'
C_RESET=$'\033[0m'

log_step() { echo -e "\n${C_CYAN}==>${C_RESET} \033[1m$*\033[0m"; }
log_ok()   { echo -e "  ${C_GREEN}✓${C_RESET} $*"; }
log_warn() { echo -e "  ${C_YELLOW}!${C_RESET} $*"; }
log_err()  { echo -e "  ${C_RED}✗${C_RESET} $*" >&2; }
log_info() { echo -e "  ${C_BLUE}•${C_RESET} $*"; }

print_banner() {
    cat <<EOF
${C_CYAN}
  ███████╗███████╗██████╗ ██████╗  █████╗ ███╗   ██╗████████╗██╗███╗   ██╗██╗   ██╗███╗   ███╗
  ██╔════╝██╔════╝██╔══██╗██╔══██╗██╔══██╗████╗  ██║╚══██╔══╝██║████╗  ██║██║   ██║████╗ ████║
  ███████╗█████╗  ██████╔╝██████╔╝███████║██╔██╗ ██║   ██║   ██║██╔██╗ ██║██║   ██║██╔████╔██║
  ╚════██║██╔══╝  ██╔══██╗██╔═══╝ ██╔══██║██║╚██╗██║   ██║   ██║██║╚██╗██║██║   ██║██║╚██╔╝██║
  ███████║███████╗██║  ██║██║     ██║  ██║██║ ╚████║   ██║   ██║██║ ╚████║╚██████╔╝██║ ╚═╝ ██║
  ╚══════╝╚══════╝╚═╝  ╚═╝╚═╝     ╚═╝  ╚═╝╚═╝  ╚═══╝   ╚═╝   ╚═╝╚═╝  ╚═══╝ ╚═════╝ ╚═╝     ╚═╝
${C_RESET}
  ${C_MAGENTA}Hyprland + Quickshell + Ubuntu-Style UX + Multi-Zone Snap (2..10)${C_RESET}
  ${C_YELLOW}Modified by Eng: Zeyad Shehata${C_RESET}  ${C_DIM}|  Based on ilyamiro/serpantinum  |  v${SERP_EDITION_VERSION}${C_RESET}

EOF
}

detect_distro() {
    if [[ -r /etc/os-release ]]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        local id_like="${ID_LIKE:-}"
        case "${ID:-}" in
            ubuntu|pop|linuxmint|zorin|elementary|neon) echo "ubuntu" ;;
            debian|kali|mx)                             echo "debian" ;;
            arch|cachyos|endeavouros|manjaro|garuda)    echo "arch" ;;
            fedora|nobara|ultramarine)                  echo "fedora" ;;
            *)
                if [[ "$id_like" == *ubuntu* ]]; then echo "ubuntu"
                elif [[ "$id_like" == *debian* ]]; then echo "debian"
                elif [[ "$id_like" == *arch* ]]; then echo "arch"
                elif [[ "$id_like" == *fedora* ]]; then echo "fedora"
                else echo "unknown"
                fi
                ;;
        esac
    else
        echo "unknown"
    fi
}

run_sudo() {
    if [[ "$EUID" -eq 0 ]]; then
        "$@"
    else
        sudo "$@"
    fi
}

init_backup_dir() {
    local ts
    ts="$(date +%Y%m%d-%H%M%S)"
    BACKUP_DIR="$SERP_BACKUP_ROOT/$ts"
    export BACKUP_DIR
}

backup_path() {
    local target="$1"
    if [[ -e "$target" || -L "$target" ]]; then
        local rel="${target#"$HOME/"}"
        local dest="$BACKUP_DIR/$rel"
        mkdir -p "$(dirname "$dest")"
        cp -a "$target" "$dest"
    fi
}
