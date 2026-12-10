#!/usr/bin/env bash
# ==============================================================================
# Arch Linux / CachyOS / EndeavourOS Dependencies Installer
# Serpantinum — Modified by Eng: Zeyad Shehata
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

log_step "[Arch] Installing Hyprland, Qt6/QML6, build tools & desktop utilities..."
PACMAN_PKGS=(
    base-devel
    pkgconf
    git
    curl
    jq
    python
    hyprland
    xdg-desktop-portal-hyprland
    xdg-desktop-portal-gtk
    hyprpolkitagent
    hyprpicker
    kitty
    btop
    fastfetch
    cava
    yazi
    starship
    fzf
    fd
    bat
    eza
    zoxide
    ripgrep
    lazygit
    grim
    slurp
    wl-clipboard
    cliphist
    playerctl
    wf-recorder
    brightnessctl
    ddcutil
    qt6ct
    qt6-wayland
    qt5ct
    qt5-wayland
    qt6-multimedia
    qt6-5compat
    zbar
    tesseract
    tesseract-data-eng
    tesseract-data-ara
    imagemagick
    ffmpeg
    papirus-icon-theme
    ttf-jetbrains-mono-nerd
    noto-fonts-emoji
    pipewire
    pipewire-pulse
    wireplumber
    networkmanager
    bluez
    power-profiles-daemon
    pavucontrol
    blueman
    nwg-look
    unzip
)

AVAILABLE=()
for pkg in "${PACMAN_PKGS[@]}"; do
    if pacman -Si "$pkg" >/dev/null 2>&1; then
        AVAILABLE+=("$pkg")
    fi
done

run_sudo pacman -S --needed --noconfirm "${AVAILABLE[@]}"

# Install Quickshell from AUR if not already installed
if ! command -v quickshell >/dev/null 2>&1; then
    if command -v paru >/dev/null 2>&1; then
        log_step "[Arch] Installing quickshell via paru..."
        paru -S --needed --noconfirm quickshell-git || log_warn "Could not install quickshell-git automatically."
    elif command -v yay >/dev/null 2>&1; then
        log_step "[Arch] Installing quickshell via yay..."
        yay -S --needed --noconfirm quickshell-git || log_warn "Could not install quickshell-git automatically."
    else
        log_warn "No AUR helper (yay/paru) found. Please install 'quickshell-git' from the AUR."
    fi
fi

# PAM lockscreen config
if [[ ! -f /etc/pam.d/serpantinum ]]; then
    run_sudo tee /etc/pam.d/serpantinum >/dev/null <<'EOF'
auth        include      login
account     include      login
EOF
    run_sudo chmod 644 /etc/pam.d/serpantinum
fi

log_ok "Arch Linux system dependencies installed!"
