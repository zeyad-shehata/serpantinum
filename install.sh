#!/usr/bin/env bash
# ==============================================================================
# Serpantinum — Universal Multi-Distro Installer
# Modified by Eng: Zeyad Shehata | Based on ilyamiro/serpantinum
#
# One-Line Remote Install:
#   curl -fsSL https://raw.githubusercontent.com/zeyad-shehata/serpantinum/main/install.sh | bash
#
# Local Install:
#   git clone https://github.com/zeyad-shehata/serpantinum.git
#   cd serpantinum && ./install.sh
# ==============================================================================
set -euo pipefail

SERP_REPO_URL="${SERP_REPO_URL:-https://github.com/zeyad-shehata/serpantinum.git}"
SERP_BRANCH="${SERP_BRANCH:-main}"
SERP_STATE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/serpantinum-zeyad"
SERP_MANAGED_REPO="$SERP_STATE_DIR/repo"

# --- Bootstrap when executed remotely via `curl ... | bash` ---
SCRIPT_SOURCE="${BASH_SOURCE[0]:-}"
if [[ -z "$SCRIPT_SOURCE" || ! -f "$(dirname "$SCRIPT_SOURCE")/scripts/lib.sh" ]]; then
    echo "==> Bootstrapping Serpantinum (Modified by Eng: Zeyad Shehata)..."
    command -v git >/dev/null 2>&1 || {
        echo "Error: 'git' is required. Install git first (e.g., sudo apt install git)." >&2
        exit 1
    }
    mkdir -p "$SERP_STATE_DIR"
    if [[ -d "$SERP_MANAGED_REPO/.git" ]]; then
        git -C "$SERP_MANAGED_REPO" pull --ff-only origin "$SERP_BRANCH" || true
    else
        rm -rf "$SERP_MANAGED_REPO"
        git clone --depth 1 --branch "$SERP_BRANCH" "$SERP_REPO_URL" "$SERP_MANAGED_REPO"
    fi
    exec bash "$SERP_MANAGED_REPO/install.sh" "$@"
fi

REPO_ROOT="$(cd "$(dirname "$SCRIPT_SOURCE")" && pwd)"
# shellcheck source=scripts/lib.sh
source "$REPO_ROOT/scripts/lib.sh"

# --- CLI Options ---
AUTO_YES=false
DRY_RUN=false
PROFILE="full"
SKIP_DEPS=false
SKIP_SERPANTINUM=false
SKIP_PLUGINS=false
SKIP_TERMINAL=false
SKIP_THEMES=false
RUN_OPTIMIZE=false

usage() {
    cat <<EOF
Serpantinum Installer — Modified by Eng: Zeyad Shehata (v${SERP_EDITION_VERSION})

Usage: ./install.sh [options]

Options:
  -y, --yes               Non-interactive mode (accept defaults)
  --profile <mode>        Install profile: full (default) | minimal | dotfiles
  --skip-deps             Skip system package installation (apt/pacman/dnf)
  --skip-serpantinum      Skip upstream Serpantinum Shell installation
  --skip-plugins          Skip building native C++ Hyprland plugins
  --skip-terminal         Skip terminal/shell dotfiles (kitty, starship, bashrc, etc.)
  --skip-themes           Skip Nerd Fonts, Bibata cursor, ble.sh & OCR downloads
  --optimize              Also apply safe Linux tuning (TCP BBR, swappiness=10, TRIM)
  --dry-run               Preview actions without modifying any files
  -h, --help              Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -y|--yes)          AUTO_YES=true ;;
        --dry-run)         DRY_RUN=true ;;
        --profile)         PROFILE="${2:-full}"; shift ;;
        --skip-deps)       SKIP_DEPS=true ;;
        --skip-serpantinum) SKIP_SERPANTINUM=true ;;
        --skip-plugins)    SKIP_PLUGINS=true ;;
        --skip-terminal)   SKIP_TERMINAL=true ;;
        --skip-themes)     SKIP_THEMES=true ;;
        --optimize)        RUN_OPTIMIZE=true ;;
        -h|--help)         usage; exit 0 ;;
        *)                 log_err "Unknown option: $1"; usage; exit 1 ;;
    esac
    shift
done

case "$PROFILE" in
    full) ;;
    minimal)
        SKIP_TERMINAL=true
        SKIP_THEMES=true
        ;;
    dotfiles)
        SKIP_DEPS=true
        SKIP_SERPANTINUM=true
        SKIP_THEMES=true
        ;;
    *)
        log_err "Invalid profile: $PROFILE (expected: full | minimal | dotfiles)"
        exit 1
        ;;
esac

if [[ "$EUID" -eq 0 ]]; then
    log_err "Do NOT run install.sh as root! Run as your regular user (sudo will be requested only when needed)."
    exit 1
fi

print_banner

DISTRO="$(detect_distro)"
log_info "Detected OS family: ${C_CYAN}${DISTRO}${C_RESET}"
log_info "Source directory:   ${C_DIM}${REPO_ROOT}${C_RESET}"
log_info "Install profile:    ${C_CYAN}${PROFILE}${C_RESET}"

if [[ "$DRY_RUN" == true ]]; then
    log_warn "DRY-RUN mode enabled — no files or packages will be modified."
fi

# Interactive confirmation when running in a TTY without --yes
if [[ "$AUTO_YES" == false && -t 0 ]]; then
    echo ""
    echo -e "  ${C_CYAN}What will be installed:${C_RESET}"
    [[ "$SKIP_DEPS" == false ]]        && echo "    1. System packages for ${DISTRO} (Hyprland, Quickshell, Qt6/QML6, hyprland-dev, PipeWire, OCR)"
    [[ "$SKIP_SERPANTINUM" == false ]] && echo "    2. Upstream Serpantinum Shell (ilyamiro/serpantinum)"
    echo "    3. Portable Hyprland configs + Ubuntu Overview + Snap Zones (2..10 partitions)"
    [[ "$SKIP_PLUGINS" == false ]]     && echo "    4. Native C++23 Hyprland plugins (hypr-minimize + hypr-snapzones)"
    [[ "$SKIP_TERMINAL" == false ]]    && echo "    5. Pro Terminal suite (Kitty, Starship, Fastfetch, btop, Cava, Yazi, FZF, Zoxide)"
    [[ "$SKIP_THEMES" == false ]]      && echo "    6. JetBrainsMono Nerd Font, Bibata Cursor, ble.sh & EN+AR OCR models"
    echo "    7. Automatic timestamped backup of your existing configs before any changes"
    echo ""
    read -r -p "  Proceed with installation? [Y/n] " ans
    case "${ans:-Y}" in
        [Yy]*|"") ;;
        *) echo "Installation cancelled."; exit 0 ;;
    esac

    if [[ "$RUN_OPTIMIZE" == false && "$SKIP_DEPS" == false ]]; then
        read -r -p "  Also apply safe Linux tuning (TCP BBR, swappiness=10, weekly TRIM)? [y/N] " opt_ans
        [[ "${opt_ans:-N}" =~ ^[Yy]$ ]] && RUN_OPTIMIZE=true
    fi
fi

if [[ "$DRY_RUN" == true ]]; then
    log_ok "Dry run complete. Re-run without --dry-run to apply."
    exit 0
fi

# Keep a clean pointer to the repo for `serp-ctl update` / `serp-ctl rebuild-plugins`
mkdir -p "$SERP_STATE_DIR"
if [[ "$REPO_ROOT" != "$SERP_MANAGED_REPO" ]]; then
    if [[ ! -e "$SERP_MANAGED_REPO" || -L "$SERP_MANAGED_REPO" ]]; then
        ln -sfn "$REPO_ROOT" "$SERP_MANAGED_REPO"
    fi
fi

# --- 1. Install System Dependencies ---
if [[ "$SKIP_DEPS" == false ]]; then
    case "$DISTRO" in
        ubuntu|debian) bash "$REPO_ROOT/scripts/install-deps-ubuntu.sh" ;;
        arch)          bash "$REPO_ROOT/scripts/install-deps-arch.sh" ;;
        fedora)        bash "$REPO_ROOT/scripts/install-deps-fedora.sh" ;;
        *)
            log_warn "Unsupported distro ($DISTRO) for automatic package install."
            log_info "Please install Hyprland, Quickshell, Qt6/QML6, kitty, jq, grim, slurp, wl-clipboard manually, then re-run with --skip-deps."
            ;;
    esac
fi

# --- 2. Install Upstream Serpantinum Shell ---
if [[ "$SKIP_SERPANTINUM" == false ]]; then
    if [[ -x "$HOME/.local/bin/serpantinum" ]] || command -v serpantinum >/dev/null 2>&1; then
        log_ok "Upstream Serpantinum Shell already installed (use 'serpantinum update' to upgrade)"
    else
        log_step "Installing upstream Serpantinum Shell (ilyamiro/serpantinum)..."
        if curl -fsSL https://install.serpantinum.dev | bash; then
            log_ok "Serpantinum Shell installed"
        elif bash -c "$(curl -fsSL https://raw.githubusercontent.com/ilyamiro/serpantinum/master/install/install.sh)"; then
            log_ok "Serpantinum Shell installed via GitHub fallback"
        else
            log_warn "Upstream Serpantinum automatic install did not complete — you can run 'curl -fsSL https://install.serpantinum.dev | bash' anytime."
        fi
    fi
fi

# --- 3. Backup Existing User Configs ---
init_backup_dir
log_step "Backing up existing configurations to $BACKUP_DIR..."
for path in \
    "$HOME/.config/hypr/hyprland.conf" \
    "$HOME/.config/hypr/switcher.conf" \
    "$HOME/.config/hypr/colors.conf" \
    "$HOME/.config/quickshell/snap-zones" \
    "$HOME/.config/quickshell/ubuntu-overview" \
    "$HOME/.config/serpantinum/settings.json" \
    "$HOME/.config/kitty/kitty.conf" \
    "$HOME/.config/starship.toml" \
    "$HOME/.config/fastfetch/config.jsonc" \
    "$HOME/.config/btop/btop.conf" \
    "$HOME/.config/cava/config" \
    "$HOME/.config/yazi/yazi.toml" \
    "$HOME/.config/gtk-3.0/settings.ini" \
    "$HOME/.config/gtk-4.0/settings.ini" \
    "$HOME/.config/qt5ct/qt5ct.conf" \
    "$HOME/.config/qt6ct/qt6ct.conf"; do
    backup_path "$path"
done
log_ok "Backup checkpoint saved"

# --- 4. Install Binaries & Helper Scripts ---
log_step "Installing Serpantinum Edition scripts into ~/.local/bin..."
mkdir -p "$HOME/.local/bin"
for binfile in "$REPO_ROOT"/bin/*; do
    [[ -f "$binfile" ]] || continue
    install -m 755 "$binfile" "$HOME/.local/bin/$(basename "$binfile")"
done
log_ok "Installed CLI tools: hypr-ubuntu-snap, hypr-snap-zones, hypr-ubuntu-overview, hypr-sync-colors, serp-health, serp-shortcuts, serp-power, serp-polkit-start, serp-ctl, prime-run"

# --- 5. Auto-Detect GPU & Installed Apps (before hyprland.conf to avoid live-reload glob errors) ---
mkdir -p \
    "$HOME/.config/hypr" \
    "$HOME/.config/quickshell/snap-zones" \
    "$HOME/.config/quickshell/ubuntu-overview" \
    "$HOME/.config/serpantinum" \
    "$HOME/.config/systemd/user"

bash "$REPO_ROOT/scripts/detect-hardware.sh"

# --- 6. Compile Native C++23 Hyprland Plugins (generates plugins.conf before hyprland.conf) ---
if [[ "$SKIP_PLUGINS" == false ]]; then
    bash "$REPO_ROOT/scripts/build-plugins.sh"
else
    cat > "$HOME/.config/hypr/plugins.conf" <<'EOF'
# Native C++ plugins skipped via --skip-plugins.
# Build anytime with: serp-ctl rebuild-plugins
EOF
fi

# --- 7. Install Hyprland & Quickshell Modules ---
log_step "Installing Hyprland configs & Quickshell QML modules..."

cp "$REPO_ROOT/config/hypr/switcher.conf" "$HOME/.config/hypr/switcher.conf"
cp "$REPO_ROOT/config/hypr/colors.conf"   "$HOME/.config/hypr/colors.conf"
if [[ ! -f "$HOME/.config/hypr/user.conf" ]]; then
    cp "$REPO_ROOT/config/hypr/user.conf.example" "$HOME/.config/hypr/user.conf"
fi
# Install hyprland.conf LAST so every `source =` target already exists on live reload!
cp "$REPO_ROOT/config/hypr/hyprland.conf" "$HOME/.config/hypr/hyprland.conf"

cp "$REPO_ROOT/quickshell/snap-zones/shell.qml"      "$HOME/.config/quickshell/snap-zones/shell.qml"
cp "$REPO_ROOT/quickshell/ubuntu-overview/shell.qml" "$HOME/.config/quickshell/ubuntu-overview/shell.qml"

if [[ ! -f "$HOME/.config/serpantinum/settings.json" ]]; then
    cp "$REPO_ROOT/config/serpantinum/settings.json" "$HOME/.config/serpantinum/settings.json"
else
    log_info "Preserved existing ~/.config/serpantinum/settings.json (clean preset saved to settings.zeyad.json)"
    cp "$REPO_ROOT/config/serpantinum/settings.json" "$HOME/.config/serpantinum/settings.zeyad.json"
fi

# Systemd user path watcher for live color sync
cp "$REPO_ROOT/config/systemd/user/hypr-sync-colors.path"    "$HOME/.config/systemd/user/"
cp "$REPO_ROOT/config/systemd/user/hypr-sync-colors.service" "$HOME/.config/systemd/user/"
if command -v systemctl >/dev/null 2>&1; then
    systemctl --user daemon-reload >/dev/null 2>&1 || true
    systemctl --user enable --now hypr-sync-colors.path >/dev/null 2>&1 || true
fi
log_ok "Hyprland, Quickshell & live color-sync watcher installed"

# --- 8. Install GTK/Qt & Terminal Suite ---
log_step "Installing GTK/Qt styling configs..."
mkdir -p "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0" "$HOME/.config/qt5ct/colors" "$HOME/.config/qt6ct/colors"
cp "$REPO_ROOT/config/gtk-3.0/settings.ini" "$HOME/.config/gtk-3.0/settings.ini"
cp "$REPO_ROOT/config/gtk-4.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"
sed "s|__HOME__|$HOME|g" "$REPO_ROOT/config/qt5ct/qt5ct.conf" > "$HOME/.config/qt5ct/qt5ct.conf"
sed "s|__HOME__|$HOME|g" "$REPO_ROOT/config/qt6ct/qt6ct.conf" > "$HOME/.config/qt6ct/qt6ct.conf"

if [[ "$SKIP_TERMINAL" == false ]]; then
    log_step "Installing Pro Terminal suite (Kitty, Starship, Fastfetch, btop, Cava, Yazi, Bash)..."
    mkdir -p "$HOME/.config/kitty/themes" "$HOME/.config/fastfetch" "$HOME/.config/btop" "$HOME/.config/cava" "$HOME/.config/yazi"
    cp "$REPO_ROOT/config/kitty/kitty.conf"        "$HOME/.config/kitty/kitty.conf"
    touch "$HOME/.config/kitty/themes/serpantinum.conf"
    cp "$REPO_ROOT/config/starship/starship.toml"  "$HOME/.config/starship.toml"
    cp "$REPO_ROOT/config/fastfetch/config.jsonc"  "$HOME/.config/fastfetch/config.jsonc"
    cp "$REPO_ROOT/config/btop/btop.conf"          "$HOME/.config/btop/btop.conf"
    cp "$REPO_ROOT/config/cava/config"             "$HOME/.config/cava/config"
    cp "$REPO_ROOT/config/yazi/yazi.toml"          "$HOME/.config/yazi/yazi.toml"
    cp "$REPO_ROOT/config/shell/blerc"             "$HOME/.blerc"
    cp "$REPO_ROOT/config/shell/inputrc"           "$HOME/.inputrc"
    cp "$REPO_ROOT/config/shell/bashrc-serpantinum.sh" "$HOME/.config/serpantinum/bashrc-serpantinum.sh"

    MARKER="# >>> SERPANTINUM ZEYAD EDITION >>>"
    if [[ -f "$HOME/.bashrc" ]] && ! grep -qF "$MARKER" "$HOME/.bashrc"; then
        cat >> "$HOME/.bashrc" <<'EOF'

# >>> SERPANTINUM ZEYAD EDITION >>>
[ -f "$HOME/.config/serpantinum/bashrc-serpantinum.sh" ] && source "$HOME/.config/serpantinum/bashrc-serpantinum.sh"
# <<< SERPANTINUM ZEYAD EDITION <<<
EOF
    fi
    log_ok "Terminal suite installed"
fi

# --- 9. Fonts, Cursors, Starship, OCR & ble.sh ---
if [[ "$SKIP_THEMES" == false ]]; then
    bash "$REPO_ROOT/scripts/install-themes-fonts.sh"
fi

# --- 10. Optional Linux Kernel/Network Tuning ---
if [[ "$RUN_OPTIMIZE" == true ]]; then
    bash "$REPO_ROOT/scripts/optimize-linux.sh"
fi

# Sync border colors & reload live Hyprland session if running
"$HOME/.local/bin/hypr-sync-colors" >/dev/null 2>&1 || true
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprctl >/dev/null 2>&1; then
    hyprctl reload >/dev/null 2>&1 || true
fi

echo ""
echo -e "${C_GREEN}╔══════════════════════════════════════════════════════════════════════════╗${C_RESET}"
echo -e "${C_GREEN}║  ✓ INSTALLATION COMPLETE — Serpantinum (Modified by Eng: Zeyad Shehata) ║${C_RESET}"
echo -e "${C_GREEN}╚══════════════════════════════════════════════════════════════════════════╝${C_RESET}"
echo ""
echo -e "  ${C_CYAN}Next Steps:${C_RESET}"
echo "    1. Log out and select 'Hyprland' (or 'Hyprland (Serpantinum)') on the login screen."
echo "    2. Press Super + / or Super + F1 anytime to view the bilingual Shortcuts Guide."
echo "    3. Run 'serp-ctl health' to inspect system health, or 'serp-ctl doctor' to verify."
echo "    4. Put personal Hyprland tweaks inside ~/.config/hypr/user.conf (safe across updates!)."
echo ""
