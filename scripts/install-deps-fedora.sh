#!/usr/bin/env bash
# ==============================================================================
# Fedora Dependencies Installer for Serpantinum (Modified by Eng: Zeyad Shehata)
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

log_step "[Fedora] Enabling COPR repositories for Hyprland & Quickshell..."
run_sudo dnf install -y dnf-plugins-core || true
run_sudo dnf copr enable -y solopasha/hyprland || log_warn "Could not enable solopasha/hyprland COPR."
run_sudo dnf copr enable -y errornointernet/quickshell || log_warn "Could not enable quickshell COPR."

log_step "[Fedora] Installing Hyprland, Quickshell, Qt6/QML6, build tools & desktop utilities..."
DNF_PKGS=(
    gcc-c++
    make
    pkgconf-pkg-config
    git
    curl
    jq
    python3
    unzip
    hyprland
    hyprland-devel
    mesa-libGLES-devel
    pango-devel
    pixman-devel
    xdg-desktop-portal-hyprland
    xdg-desktop-portal-gtk
    quickshell
    kitty
    btop
    fastfetch
    cava
    fzf
    fd-find
    bat
    ripgrep
    zoxide
    grim
    slurp
    wl-clipboard
    cliphist
    playerctl
    wf-recorder
    brightnessctl
    ddcutil
    qt6ct
    qt6-qtwayland
    qt6-qtmultimedia
    qt6-qt5compat
    qt5ct
    qt5-qtwayland
    zbar
    tesseract
    tesseract-langpack-eng
    tesseract-langpack-ara
    ImageMagick
    ffmpeg-free
    papirus-icon-theme
    jetbrains-mono-fonts
    google-noto-emoji-color-fonts
    pipewire
    wireplumber
    NetworkManager
    bluez
    power-profiles-daemon
    pavucontrol
    blueman
    polkit-kde
)

run_sudo dnf install -y --skip-unavailable "${DNF_PKGS[@]}"

if [[ ! -f /etc/pam.d/serpantinum ]]; then
    run_sudo tee /etc/pam.d/serpantinum >/dev/null <<'EOF'
auth        include      login
account     include      login
EOF
    run_sudo chmod 644 /etc/pam.d/serpantinum
fi

log_ok "Fedora system dependencies installed!"
