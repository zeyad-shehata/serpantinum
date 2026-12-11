#!/usr/bin/env bash
# ==============================================================================
# Ubuntu / Debian Dependencies Installer for Serpantinum (Eng: Zeyad Shehata)
# Safe: Adds Hyprland as a separate login session; keeps GNOME/existing DE intact
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

REAL_USER="${SUDO_USER:-$USER}"
REAL_HOME="$(getent passwd "$REAL_USER" | cut -d: -f6)"

log_step "[Ubuntu/Debian] Updating APT package lists & base tools..."
run_sudo apt-get update -qq
run_sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
    software-properties-common curl ca-certificates gnupg git pkg-config build-essential

# Add Quickshell PPA on Ubuntu derivatives
if [[ "$(detect_distro)" == "ubuntu" ]]; then
    log_step "[Ubuntu] Adding Quickshell PPA (ppa:avengemedia/danklinux)..."
    run_sudo add-apt-repository -y ppa:avengemedia/danklinux || log_warn "PPA add returned non-zero; continuing..."
    run_sudo apt-get update -qq
fi

log_step "[Ubuntu/Debian] Installing Hyprland, Quickshell, Qt6/QML6, Plugin Dev Headers & Desktop Tools..."
PKGS=(
    # Wayland Compositor & Plugin Headers
    hyprland
    hyprland-dev
    libgles-dev
    libgl-dev
    libpangocairo-1.0-dev
    libpixman-1-dev
    xdg-desktop-portal-hyprland
    xdg-desktop-portal-gtk
    quickshell

    # Terminal, Monitors & Modern CLI
    kitty
    cava
    fastfetch
    btop
    jq
    file
    fzf
    fd-find
    bat
    ripgrep
    zoxide
    unzip

    # Wayland Capture, Clipboard, Audio, Brightness, OCR & QR
    grim
    slurp
    wl-clipboard
    cliphist
    playerctl
    wf-recorder
    brightnessctl
    ddcutil
    zbar-tools
    tesseract-ocr
    tesseract-ocr-eng
    tesseract-ocr-ara
    imagemagick
    ffmpeg
    hyprpicker

    # Qt6/QML6 & Qt5 Styling
    qt6ct
    qt6-wayland
    qt5ct
    qtwayland5
    qml6-module-qtmultimedia
    qml6-module-qt5compat-graphicaleffects
    qml6-module-qtquick-effects
    qml6-module-qtquick-layouts
    qml6-module-qtquick-controls
    qml6-module-qtquick-particles
    qml6-module-qtquick-shapes
    qml6-module-qtquick-window
    qml6-module-qtcore
    qml6-module-qt-labs-folderlistmodel
    qml6-module-qt-labs-platform

    # Themes, Fonts & Desktop Utilities
    adwaita-icon-theme
    papirus-icon-theme
    adw-gtk-theme
    fonts-jetbrains-mono
    fonts-noto-color-emoji
    pavucontrol
    blueman
    network-manager-gnome
    nwg-look

    # Audio, Network, Bluetooth, Power & Polkit
    pipewire
    pipewire-pulse
    pipewire-alsa
    wireplumber
    network-manager
    bluez
    power-profiles-daemon
    polkit-kde-agent-1
)

INSTALL_LIST=()
for pkg in "${PKGS[@]}"; do
    if apt-cache show "$pkg" >/dev/null 2>&1; then
        INSTALL_LIST+=("$pkg")
    else
        log_warn "Skipping unavailable optional package: $pkg"
    fi
done

if [[ "${#INSTALL_LIST[@]}" -gt 0 ]]; then
    run_sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "${INSTALL_LIST[@]}"
fi

log_step "[Ubuntu/Debian] Configuring PAM service for Serpantinum lockscreen..."
run_sudo tee /etc/pam.d/serpantinum >/dev/null <<'EOF'
-auth       sufficient   pam_fprintd.so
auth        include      login
account     include      login
EOF
run_sudo chmod 644 /etc/pam.d/serpantinum
log_ok "Configured /etc/pam.d/serpantinum"

log_step "[Ubuntu/Debian] Ensuring Hyprland Wayland session entry exists..."
if [[ ! -f /usr/share/wayland-sessions/hyprland.desktop ]]; then
    run_sudo mkdir -p /usr/share/wayland-sessions
    run_sudo tee /usr/share/wayland-sessions/hyprland.desktop >/dev/null <<'EOF'
[Desktop Entry]
Name=Hyprland (Serpantinum)
Comment=Hyprland Wayland compositor with Serpantinum Shell (Eng: Zeyad Shehata Edition)
Exec=Hyprland
Type=Application
DesktopNames=Hyprland
EOF
fi
log_ok "Wayland session ready: /usr/share/wayland-sessions/hyprland.desktop"

# Link user-installed binaries into /usr/local/bin if present
run_sudo mkdir -p /usr/local/bin
for bin in serpantinum serpantinumd serpantinum-core serpantinum-audio serpantinum-gamma matugen ski satty starship yazi; do
    if [[ -x "$REAL_HOME/.local/bin/$bin" || -L "$REAL_HOME/.local/bin/$bin" ]]; then
        run_sudo ln -sf "$REAL_HOME/.local/bin/$bin" "/usr/local/bin/$bin"
    fi
done

log_ok "Ubuntu/Debian system dependencies installed!"
